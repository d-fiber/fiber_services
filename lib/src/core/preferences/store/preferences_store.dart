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

import 'package:fiber_observable/observable.dart';
import 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/keyed_preference.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/store/key_bindings.dart';
import 'package:fiber_services/src/core/preferences/store/loaded_values.dart';
import 'package:fiber_services/src/core/preferences/store/write_queue.dart';
import 'package:meta/meta.dart';

/// Opens the storage the preferences are read from and written to.
typedef _OpenStorage = Future<PreferencesStorage> Function();

/// Every preference of the app at once.
///
/// Use it for what concerns all the preferences rather than one of them:
/// the keys saved, the reset of one preference, or the reset of all of them
/// when the user signs out. The app and its services read it with
/// `Preferences.store`.
///
/// ```dart
/// Future<void> signOut() async {
///   await Preferences.store.clear();
/// }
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
  static final Observable<bool> isLoaded = _isLoaded.asObservable();

  PreferencesStore._({
    required this._storage,
    required this._vault,
    required this._values,
    required this.issues,
  });

  /// The store [load] loaded.
  ///
  /// Throws a [PreferencesNotInitializedError] before [load] completes and
  /// after [unload].
  @internal
  static PreferencesStore get current =>
      _current ?? (throw PreferencesNotInitializedError());

  static PreferencesStore? get _current => _loaded;

  static set _current(PreferencesStore? store) {
    _loaded = store;
    _isLoaded.value = store != null;
  }

  /// The keys kept now, each one written by a preference or left by an
  /// older version of the app.
  Set<PreferenceKey> get keys => _values.keys;

  /// Reads every value of the storage [open] gives, decrypted with [vault],
  /// and makes them the [current] store.
  ///
  /// Calling it again gives the same future; after a failure, a later call
  /// tries again.
  @internal
  static Future<void> load({
    required _OpenStorage open,
    required ValueVault vault,
  }) {
    final current = _loading;
    if (current != null) return current;
    late final Future<void> loading;
    loading = _load(open: open, vault: vault).catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      if (identical(_loading, loading)) _loading = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
    return _loading = loading;
  }

  /// Forgets the [current] store and closes its storage.
  ///
  /// It does not wait for the writes: one already started is saved, one
  /// still waiting returns `false`. The streams of the preferences end, and
  /// a preference read after it throws a [PreferencesNotInitializedError]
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
  static Future<void> _unloadAfter({
    required Future<void>? previous,
    required Future<void>? loading,
  }) async {
    await _settled(previous);
    await _settled(loading);
    final store = _current;
    _current = null;
    await store?._close();
  }

  /// Whether a value is kept under [key], rather than read as the default
  /// value of its preference.
  bool contains(PreferenceKey key) => _values.contains(key);

  /// Whether the storage keeps a row under [key], even one that could not
  /// be read, such as a text that is not JSON.
  @internal
  bool hasRow(PreferenceKey key) => _values.hasRow(key);

  /// Removes the value of [preference], which then reads its default
  /// value.
  ///
  /// Returns `false`, and changes nothing, when the storage did not remove
  /// it.
  Future<bool> reset(KeyedPreference preference) {
    bind(preference);
    return runInOrder(() => remove(preference.key));
  }

  /// Removes every value saved, so that each preference reads its default
  /// value, as on the first launch of the app.
  ///
  /// Returns `false`, and changes nothing, when the storage did not remove
  /// them.
  Future<bool> clear() => runInOrder(() async {
    if (_values.isEmpty) return true;
    if (_isClosed || !await _succeeds(_storage.clear)) return false;
    final cleared = _values.keys;
    _values.forgetAll();
    cleared.forEach(_notify);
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

  /// The decoded JSON kept under [key], `null` when none is.
  @internal
  Object? jsonOf(PreferenceKey key) => _values.jsonOf(key);

  /// The key, each time the value kept under [key] changes; it ends when
  /// the store is unloaded.
  @internal
  Stream<PreferenceKey> changesOf(PreferenceKey key) {
    if (_isClosed) return const Stream.empty();
    // Closed with the store, in _close.
    // ignore: close_sinks
    final changes = _changes.putIfAbsent(
      key,
      () => StreamController.broadcast(
        sync: true,
        onCancel: () => _changes.remove(key),
      ),
    );
    return changes.stream;
  }

  /// Saves [json] under [key], encrypted when the preferences of [key]
  /// are, then tells them.
  ///
  /// [decoded], when given, is what decoding [json] gives, a text, a number
  /// or a boolean, so that it is not decoded again.
  ///
  /// Returns `false`, and changes nothing, when the storage did not keep
  /// it or the store was unloaded.
  @internal
  Future<bool> save({
    required PreferenceKey key,
    required String json,
    Object? decoded,
  }) async {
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
  @internal
  Future<bool> remove(PreferenceKey key) async {
    if (_isClosed) return false;
    if (!_values.hasRow(key)) return true;
    if (!await _succeeds(() => _storage.delete(key))) return false;
    if (!_isClosed) {
      _values.forget(key);
      _notify(key);
    }
    return true;
  }

  /// Tells the listeners of [key] that its value changed.
  void _notify(PreferenceKey key) => _changes[key]?.add(key);

  /// Writes [json] under [key] in the storage, encrypted when needed.
  Future<void> _persist({
    required PreferenceKey key,
    required String json,
  }) async {
    final cipher = _bindings.isEncrypted(key) ? await _vault.cipher() : null;
    if (cipher == null) {
      await _storage.write(key: key, json: json);
      _values.markPlain(key);
      return;
    }
    await _storage.write(
      key: key,
      json: cipher.encrypt(key: key, json: json),
    );
    _values.markEncrypted(key);
  }

  /// Writes the value of [key] again when it is saved encrypted for a
  /// plain preference, or the other way round.
  ///
  /// It emits nothing. When the storage refuses it, the next launch tries
  /// again.
  void _rewriteAsDeclared(PreferenceKey key) {
    if (!_vault.encrypts ||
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

  Future<void> _close() async {
    _isClosed = true;
    final changes = [..._changes.values];
    _changes.clear();
    await Future.wait([for (final controller in changes) controller.close()]);
    await _storage.close();
  }

  /// Opens the storage and makes its values the [current] store.
  ///
  /// Nothing is deleted: a row that cannot be read is kept as it is, and
  /// reads the default value of its preference until a write replaces it.
  static Future<void> _load({
    required _OpenStorage open,
    required ValueVault vault,
  }) async {
    await _settled(_unloading);
    final storage = await open();
    try {
      final opened = await vault.open(await storage.readAll());
      _current = PreferencesStore._(
        storage: storage,
        vault: vault,
        values: LoadedValues(opened),
        issues: List.unmodifiable(opened.issues),
      );
    } on Object {
      await storage.close();
      rethrow;
    }
  }

  /// Completes once [future] does, whether it failed or not.
  static Future<void> _settled(Future<void>? future) async =>
      future?.then<void>((_) {}, onError: (Object _) {});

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
