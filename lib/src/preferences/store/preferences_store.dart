// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'dart:async';
import 'dart:convert';

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/key/keyed_preference.dart';
import 'package:fiber_services/src/preferences/key/preference_key.dart';
import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/preferences/store/key_bindings.dart';
import 'package:fiber_services/src/preferences/store/loaded_values.dart';
import 'package:fiber_services/src/preferences/store/write_queue.dart';
import 'package:meta/meta.dart';

/// Sets up the storage the preferences are read from and written to.
typedef _StorageFactory = Future<PreferencesStorage> Function();

/// Every preference of the app at once.
///
/// Use it for what concerns all the preferences rather than one of them:
/// the keys saved, the reset of one preference, or the reset of all of them
/// when the user signs out. The app and its services read it with
/// `Preferences.store`, and name the values they act on with a selector:
///
/// ```dart
/// Future<void> signOut() async {
///   await Preferences.store.all.delete();
/// }
///
/// Preferences.store.all.get();                          // the keys kept
/// Preferences.store.key(const PreferenceKey('theme')).exists();
/// await Preferences.store.keys(const [PreferenceKey('token'), PreferenceKey('user')]).delete();
/// ```
final class PreferencesStore {
  static PreferencesStore? _loaded;
  static final ObservableBoolean _isLoaded = ObservableBoolean();
  static Future<void>? _loading;

  /// The last [unload], which a [load] asked for after it waits for.
  static Future<void>? _unloading;
  final PreferencesStorage _storage;
  final ValueVault _vault;
  final LoadedValues _values;
  final KeyBindings _bindings = KeyBindings();
  final WriteQueue _writes = WriteQueue();

  /// What kept the values of encrypted preferences from being read when
  /// the preferences were loaded, empty when nothing did.
  ///
  /// Each preference concerned reads its default value. An issue names
  /// keys, never values, so it can be written to the logs as it is.
  ///
  /// ```dart
  /// for (final issue in Preferences.store.issues) {
  ///   Logan.warning(issue.message);
  /// }
  /// ```
  final List<PreferenceEncryptionIssue> issues;

  /// The changes of each key followed now, sent once they are saved.
  ///
  /// One controller per key, so that a write wakes the listeners of its
  /// key only, however many other preferences are followed.
  final Map<PreferenceKey, StreamController<PreferenceKey>> _changes = {};
  bool _isClosed = false;

  /// Whether [load] completed and [unload] was not called since.
  @internal
  static final Observable<bool> isLoaded = _isLoaded.observable();

  PreferencesStore._({required this._storage, required this._vault, required this._values, required this.issues});

  /// The store [load] loaded.
  ///
  /// Throws a [NotInitializedError] naming `Preferences` before [load]
  /// completes and after [unload].
  @internal
  static PreferencesStore get current => _current ?? (throw notInitialized());

  /// The error of a preference used while no preferences are loaded.
  @internal
  static NotInitializedError notInitialized() => NotInitializedError(
    name: 'Preferences',
    remedy:
        'await FiberServices.initialize() in main before runApp, or, in a test, await '
        'Preferences.initialize(storage: MemoryPreferencesStorage()) first',
  );

  static PreferencesStore? get _current => _loaded;

  static set _current(PreferencesStore? store) {
    _loaded = store;
    _isLoaded.value = store != null;
  }

  /// Every value kept, each one written by a preference or left by an
  /// older version of the app: `all.get()` lists their keys, `all.delete()`
  /// removes them all, so that each preference reads its default value, as
  /// on the first launch of the app.
  PreferencesSelection get all => PreferencesSelection._(store: this, keys: null);

  /// The value kept under [key]: `key(k).exists()` tells whether the
  /// storage keeps a row under it, even one that could not be read, and
  /// `key(k).delete()` removes it.
  PreferenceAtKey key(PreferenceKey key) => PreferenceAtKey._(store: this, key: key);

  /// The values kept under [keys], as [all] does for every key.
  PreferencesSelection keys(List<PreferenceKey> keys) => PreferencesSelection._(store: this, keys: List.unmodifiable(keys));

  /// Reads every value of the storage [storage] gives, decrypted with [vault],
  /// and makes them the [current] store.
  ///
  /// Calling it again gives the same future; after a failure, a later call
  /// tries again.
  @internal
  static Future<void> load({required _StorageFactory storage, required ValueVault vault}) {
    final current = _loading;
    if (current != null) return current;
    late final Future<void> loading;
    loading = _load(storage: storage, vault: vault).catchError((Object error, StackTrace stackTrace) {
      if (identical(_loading, loading)) _loading = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
    return _loading = loading;
  }

  /// Forgets the [current] store and disposes its storage.
  ///
  /// It does not wait for the writes: one already started is saved, one
  /// still waiting returns `false`. The streams of the preferences end, and
  /// a preference read after it throws a [NotInitializedError]
  /// until [load] runs again. A [load] asked for before it completes runs
  /// after it.
  @internal
  static Future<void> unload() {
    final loading = _loading;
    _loading = null;
    return _unloading = _unloadAfter(previous: _unloading, loading: loading);
  }

  /// Releases the store [loading] loads, once the [previous] unload
  /// completed.
  static Future<void> _unloadAfter({required Future<void>? previous, required Future<void>? loading}) async {
    await _settled(previous);
    await _settled(loading);
    final store = _current;
    _current = null;
    await store?._dispose();
  }

  /// Whether a value is kept under [key], rather than read as the default
  /// value of its preference.
  bool contains(PreferenceKey key) => _values.contains(key);

  /// Removes the value of [preference], which then reads its default
  /// value.
  ///
  /// Returns `false`, and changes nothing, when the storage did not remove
  /// it.
  Future<bool> reset(KeyedPreference preference) {
    bind(preference);
    return runInOrder(() => _remove(preference.key));
  }

  /// Removes every value saved, in the order of the writes.
  Future<bool> _removeEvery() => runInOrder(() async {
    if (_values.isEmpty) return true;
    if (_isClosed || !await _succeeds(_storage.all.delete)) return false;
    final removed = _values.keys;
    _values.reset();
    removed.forEach(_notify);
    return true;
  });

  /// Removes the values of [keys], in the order of the writes, one key
  /// after the other: it stops at the first the storage did not remove.
  Future<bool> _removeKeys(List<PreferenceKey> keys) => runInOrder(() async {
    for (final key in keys) {
      if (!await _remove(key)) return false;
    }
    return true;
  });

  /// Runs [write] after the writes asked for before it.
  @internal
  Future<bool> runInOrder(PreferenceWrite write) => _writes.run(write);

  /// Checks that [preference] is the only type of preference read with its
  /// key, and that they all keep it encrypted or none does.
  ///
  /// A value saved plain for an encrypted preference, or the other way
  /// round, is saved again as declared.
  ///
  /// Throws a [PreferenceKeyConflictError] when a preference of another
  /// type was read with the same key, and a
  /// [PreferenceEncryptionConflictError] when one of them is encrypted and
  /// the other is not.
  @internal
  void bind(KeyedPreference preference) {
    if (_bindings.add(preference)) {
      _rewriteAsDeclared(preference.key);
    }
  }

  /// The key, each time the value kept under [key] changes; it ends when
  /// the store is unloaded.
  Stream<PreferenceKey> _changesOf(PreferenceKey key) {
    if (_isClosed) return const Stream.empty();
    return _changes.putIfAbsent(key, () => _changesController(key)).stream;
  }

  /// The controller of the changes of [key], closed with the store in
  /// [_dispose], or once its last listener left.
  StreamController<PreferenceKey> _changesController(PreferenceKey key) =>
      StreamController.broadcast(sync: true, onCancel: () => _changes.remove(key));

  /// Saves [json] under [key], encrypted when the preferences of [key]
  /// are, then tells them.
  ///
  /// [decoded], when given, is what decoding [json] gives, a text, a number
  /// or a boolean, so that it is not decoded again.
  ///
  /// Returns `false`, and changes nothing, when the storage did not keep
  /// it or the store was unloaded.
  Future<bool> _save({required PreferenceKey key, required String json, Object? decoded}) async {
    if (_isClosed || !await _succeeds(() => _persist(key: key, json: json))) {
      return false;
    }
    if (!_isClosed) {
      _values.hold(key: key, json: json, decoded: decoded);
      _notify(key);
    }
    return true;
  }

  /// Removes the value of [key], then tells the preferences of [key].
  ///
  /// Returns `false`, and changes nothing, when the storage did not remove
  /// it or the store was unloaded.
  Future<bool> _remove(PreferenceKey key) async {
    if (_isClosed) return false;
    if (!_values.hasRow(key)) return true;
    if (!await _succeeds(_storage.key(key.text).delete)) return false;
    if (!_isClosed) {
      _values.forget(key);
      _notify(key);
    }
    return true;
  }

  /// Tells the listeners of [key] that its value changed.
  void _notify(PreferenceKey key) => _changes[key]?.add(key);

  /// Writes [json] under [key] in the storage, encrypted when needed.
  Future<void> _persist({required PreferenceKey key, required String json}) async {
    final cipher = _bindings.isEncrypted(key) ? await _vault.cipher() : null;
    if (cipher == null) {
      await _storage.key(key.text).save(json);
      _values.markPlain(key);
      return;
    }
    await _storage.key(key.text).save(cipher.encrypt(key: key, json: json));
    _values.markEncrypted(key);
  }

  /// Writes the value of [key] again when it is saved encrypted for a
  /// plain preference, or the other way round.
  ///
  /// It emits nothing. When the storage refuses it, the next launch tries
  /// again.
  void _rewriteAsDeclared(PreferenceKey key) {
    if (!_vault.isEncrypting ||
        !_values.contains(key) ||
        _values.isStoredEncrypted(key) == _bindings.isEncrypted(key)) {
      return;
    }
    unawaited(
      runInOrder(() async {
        final json = _values.jsonOf(key);
        if (_isClosed || json == null) return true;
        return _succeeds(() => _persist(key: key, json: jsonEncode(json)));
      }),
    );
  }

  Future<void> _dispose() async {
    _isClosed = true;
    final changes = [..._changes.values];
    _changes.clear();
    await Future.wait([for (final controller in changes) controller.close()]);
    await _storage.dispose();
  }

  /// Sets the storage up and makes its values the [current] store.
  ///
  /// Nothing is deleted: a row that cannot be read is kept as it is, and
  /// reads the default value of its preference until a write replaces it.
  static Future<void> _load({required _StorageFactory storage, required ValueVault vault}) async {
    await _settled(_unloading);
    final ready = await storage();
    try {
      final opened = await vault.open(await ready.all.get());
      _current = PreferencesStore._(
        storage: ready,
        vault: vault,
        values: LoadedValues(opened),
        issues: List.unmodifiable(opened.issues),
      );
    } on Object {
      await ready.dispose();
      rethrow;
    }
  }


  /// Completes once [future] does, whether it failed or not.
  static Future<void> _settled(Future<void>? future) async => future?.then<void>((_) {}, onError: (Object _) {});

  /// Whether [action] completed without throwing.
  static Future<bool> _succeeds(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on Object {
      return false;
    }
  }
}

/// The values a [PreferencesStore] keeps under some keys, or under every
/// key, as its `all` and `keys(ks)` give them.
///
/// ```dart
/// Preferences.store.all.get();      // the keys kept
/// await Preferences.store.all.delete();
/// ```
final class PreferencesSelection {
  final PreferencesStore _store;

  /// The keys selected, `null` for every key.
  final List<PreferenceKey>? _keys;

  const PreferencesSelection._({required PreferencesStore store, required List<PreferenceKey>? keys})
    : _store = store,
      _keys = keys;

  /// The keys selected that hold a value now, in the order they were kept.
  List<PreferenceKey> get() {
    final kept = _store._values.keys;
    final keys = _keys;
    return keys == null ? kept : [for (final key in keys) if (kept.contains(key)) key];
  }

  /// How many of the keys selected hold a value now.
  int count() => get().length;

  /// Whether one of the keys selected holds a value now.
  bool exists() => get().isNotEmpty;

  /// Removes the values selected, so that each preference concerned reads
  /// its default value, after the writes asked for before.
  ///
  /// Returns `false` when the storage did not remove them.
  Future<bool> delete() {
    final keys = _keys;
    return keys == null ? _store._removeEvery() : _store._removeKeys(keys);
  }
}

/// The value a [PreferencesStore] keeps under one key, as its `key(k)`
/// gives it.
///
/// ```dart
/// final theme = Preferences.store.key(const PreferenceKey('theme'));
/// theme.exists();       // true
/// await theme.delete();
/// ```
final class PreferenceAtKey {
  final PreferencesStore _store;
  final PreferenceKey _key;

  const PreferenceAtKey._({required PreferencesStore store, required PreferenceKey key}) : _store = store, _key = key;

  /// The decoded JSON kept under the key, `null` when none is.
  @internal
  Object? get() => _store._values.jsonOf(_key);

  /// The key, each time the value kept under it changes; it ends when the
  /// store is unloaded.
  @internal
  Stream<PreferenceKey> stream() => _store._changesOf(_key);

  /// Whether the storage keeps a row under the key, even one that could
  /// not be read, such as a text that is not JSON.
  bool exists() => _store._values.hasRow(_key);

  /// Saves [json] under the key, encrypted when the preferences of the key
  /// are, then tells them.
  ///
  /// [decoded], when given, is what decoding [json] gives, a text, a number
  /// or a boolean, so that it is not decoded again.
  ///
  /// Returns `false`, and changes nothing, when the storage did not keep
  /// it or the store was unloaded.
  @internal
  Future<bool> save(String json, {Object? decoded}) => _store._save(key: _key, json: json, decoded: decoded);

  /// Removes the value of the key, then tells the preferences of the key.
  ///
  /// Returns `false`, and changes nothing, when the storage did not remove
  /// it or the store was unloaded. It does not wait for the writes asked
  /// for before: a preference calls it from its own ordered write.
  Future<bool> delete() => _store._remove(_key);
}
