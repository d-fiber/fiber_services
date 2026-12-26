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
import 'package:fiber_services/src/preferences/codecs/json_equality.dart';
import 'package:fiber_services/src/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/key/keyed_preference.dart';
import 'package:fiber_services/src/preferences/key/preference_key.dart';
import 'package:fiber_services/src/preferences/store/preferences_store.dart';
import 'package:meta/meta.dart';

/// A value the app keeps between two launches under [key], read as
/// [defaultValue] while nothing is kept.
///
/// Use it for the small things the app remembers: a theme, a flag, a
/// counter, the last screen opened. Without it, each read and each write
/// repeats the key by hand and casts what comes back, and a typo only shows
/// on a user's phone. A preference is declared once, typed, and is an
/// [Observable]: [value] reads it without waiting, [stream] follows it.
///
/// Declare each preference as a private top-level `final` of the file of
/// the service that reads it, with the typed subclasses, and their `OrNull`
/// twin for a value that may be missing. Only that file reads and writes
/// it; the app reads it through the contract of the service:
///
/// ```dart
/// final PreferenceBoolean _isLegalAccepted = PreferenceBoolean(key: 'legal_accepted');
/// final PreferenceStringOrNull _originalUrl = PreferenceStringOrNull(key: 'original_url');
/// final PreferenceEnumeration<ThemeMode> _theme = PreferenceEnumeration(
///   key: 'theme',
///   defaultValue: ThemeMode.system,
///   values: ThemeMode.values,
/// );
///
/// _isLegalAccepted.value; // false
/// await _isLegalAccepted.set(true);
/// ```
///
/// Every preference has the same members, whatever its type: [value],
/// [stream], [key], [defaultValue], [isEncrypted], [isStored], [set],
/// [update] and [reset]. A change that depends on the value now goes
/// through [update], which runs after the writes before it:
///
/// ```dart
/// await _launchCount.update((count) => count + 1);
/// ```
///
/// `FiberServices.initialize()` loads every preference before the `initialize()`
/// of the services, so a service can read its preferences there. Reading a
/// preference before that throws a `NotInitializedError`. Two
/// preferences of different types declared with the same key throw a
/// [PreferenceKeyConflictError].
///
/// For a secret such as a token, every typed preference has an `encrypted`
/// constructor:
///
/// ```dart
/// final PreferenceStringOrNull _refreshToken = PreferenceStringOrNull.encrypted(key: 'refresh_token');
/// ```
abstract base class Preference<T> implements Observable<T>, KeyedPreference {
  /// The key the value is kept under. It never changes once the app was
  /// published: a new key reads the default value on every device.
  @override
  final PreferenceKey key;

  /// The value read while nothing is kept under [key], or when what is
  /// kept cannot be read as a [T].
  final T defaultValue;

  /// Whether the value is encrypted with a key of its own, so that it stays
  /// unreadable even to whoever can open the database: `true` for a
  /// preference built with its `encrypted` constructor. On the web it is
  /// kept in plain text, like the rest of the database.
  ///
  /// [value] and [stream] behave the same either way.
  @override
  final bool isEncrypted;
  final PreferenceCodec<T> _codec;

  /// The store whose key check this preference already passed.
  PreferencesStore? _boundStore;

  /// The value last read, so that a read does not decode it again.
  _CachedValue<T>? _cache;

  /// The value now, then each new value once it is saved. A value equal to
  /// the previous one is not sent again, and the stream ends on
  /// `Preferences.dispose()`.
  ///
  /// It can be listened to any number of times. Listened while the
  /// preferences are not loaded, it sends a
  /// `NotInitializedError` and ends.
  ///
  /// ```dart
  /// isDarkMode.stream.listen(applyTheme);
  /// ```
  @override
  late final Stream<T> stream = Stream<T>.multi(_follow);

  /// The preference kept under [key], [defaultValue] while nothing is, turned
  /// into JSON by `codec`.
  ///
  /// Throws a [PreferenceInvalidKeyError] when [key] is empty or only white
  /// space.
  Preference({required String key, required this.defaultValue, required this._codec})
    : key = _checked(key),
      isEncrypted = false;

  /// The same preference as [Preference.new], kept encrypted with a key of its
  /// own, so that it stays unreadable even to whoever can open the database. On the web it is kept in plain text, like the rest of the
  /// database.
  Preference.encrypted({required String key, required this.defaultValue, required this._codec})
    : key = _checked(key),
      isEncrypted = true;

  /// The value now: the one kept under [key], or [defaultValue].
  ///
  /// Throws a `NotInitializedError` before
  /// `Preferences.initialize()`.
  @override
  T get value => _read(_store());

  /// Whether a value is kept under [key], rather than [defaultValue] read
  /// because none is.
  bool get isStored => _store().contains(key);

  /// Saves [value], then sends it to [stream].
  ///
  /// Returns `false`, and sends nothing, when the database did not save it.
  /// Setting the value it already has does nothing and returns `true`.
  /// Setting `null` on a nullable preference removes the value. Of two
  /// `set` calls started together, the second one wins.
  ///
  /// Throws a [PreferenceNotEncodableError] when the codec turns [value]
  /// into something that is not JSON.
  ///
  /// ```dart
  /// final saved = await originalUrl.set('/jobs/42');
  /// ```
  Future<bool> set(T value) async {
    final store = _store();
    final next = normalize(value);
    return store.runInOrder(() => _write(store: store, next: next));
  }

  /// Saves what [change] makes of the value now, as [set] does.
  ///
  /// Two updates started together both count: the second one sees the
  /// value the first one saved.
  ///
  /// ```dart
  /// await _launchCount.update((count) => count + 1);
  /// ```
  Future<bool> update(T Function(T value) change) async {
    final store = _store();
    return store.runInOrder(() => _write(store: store, next: normalize(change(_read(store)))));
  }

  /// A read-only view of this preference, for a service that hands it out
  /// through its contract: the view reads [value] and follows [stream], and
  /// has no [set], so a screen cannot change the preference by casting what
  /// the service returns.
  ///
  /// ```dart
  /// @override
  /// Observable<bool> get isDoneShown => _isDoneShown.observable();
  /// ```
  // Named like `MutableObservable.observable()` of fiber_observable.
  // ignore: use_to_and_as_if_applicable
  Observable<T> observable() => _PreferenceView(this);

  /// Removes the saved value, so the preference reads [defaultValue] again.
  ///
  /// Returns `false`, and changes nothing, when the database did not remove
  /// it.
  Future<bool> reset() => _store().reset(this);

  /// [value] as this preference keeps it, for a subclass that bounds or
  /// copies its values.
  @protected
  T normalize(T value) => value;

  /// Keeps [next], a value already normalized, in [store], unless the
  /// storage already keeps it.
  ///
  /// A row the preference cannot read, such as a text of another type or a
  /// value out of the bounds declared since, is replaced even when it reads
  /// as [next], so that the choice of the user outlives a later version
  /// that reads the row again.
  Future<bool> _write({required PreferencesStore store, required T next}) {
    if (next == null) return store.key(key).delete();
    final stored = store.key(key).get();
    final encoded = _codec.encode(next);
    final isSame = stored == null ? false : isSameJson(encoded, stored);
    if (isSame ?? false) return Future.value(true);
    final json = _jsonOf(value: next, encoded: encoded);
    if (stored == null) {
      if (!store.key(key).exists() && _isDefault(next: next, encoded: encoded)) {
        return Future.value(true);
      }
    } else if (isSame == null && json == jsonEncode(stored)) {
      return Future.value(true);
    }
    return store
        .key(key)
        .save(json, decoded: encoded is String || encoded is num || encoded is bool ? encoded : null);
  }

  /// Whether [next], which the codec turned into [encoded], is the
  /// [defaultValue].
  bool _isDefault({required T next, required Object? encoded}) {
    final initial = defaultValue;
    if (isSameValue(next, initial)) return true;
    if (initial == null) return false;
    return isSameJson(encoded, _codec.encode(initial)) ?? _jsonOf(value: next, encoded: encoded) == _encode(initial);
  }

  /// The loaded store, once it checked that [key] is not used by another
  /// type of preference.
  PreferencesStore _store() {
    final store = PreferencesStore.current;
    if (!identical(store, _boundStore)) {
      store.bind(this);
      _boundStore = store;
    }
    return store;
  }

  /// Sends the value now to [controller], then each different value saved.
  void _follow(MultiStreamController<T> controller) {
    final PreferencesStore store;
    try {
      store = _store();
    }
    // A mistake of declaration is sent to the listener rather than lost.
    // ignore: avoid_catching_errors
    on PreferenceSetupError catch (error, stackTrace) {
      controller
        ..addErrorSync(error, stackTrace)
        ..closeSync();
      return;
    }
    var last = _read(store);
    controller.add(last);
    final subscription = store.key(key).stream().listen((_) {
      final next = _read(store);
      if (_isSame(next: next, last: last)) return;
      last = next;
      controller.add(next);
    }, onDone: controller.close);
    controller.onCancel = subscription.cancel;
  }

  /// The value [store] keeps under [key], or [defaultValue].
  T _read(PreferencesStore store) {
    final json = store.key(key).get();
    final cache = _cache;
    if (cache != null && cache.holds(store: store, json: json)) {
      return cache.value;
    }
    final value = json == null ? defaultValue : _decode(json);
    _cache = _CachedValue(store: store, json: json, value: value);
    return value;
  }

  /// The value [json] holds, or [defaultValue] when the codec cannot read
  /// it.
  T _decode(Object json) {
    try {
      return normalize(_codec.decode(json));
    }
    // A missing codec is a mistake of the app, not a value to forget.
    // ignore: avoid_catching_errors
    on PreferenceCodecMissingError {
      rethrow;
    } on Object {
      return defaultValue;
    }
  }

  /// [value] as the JSON text kept under [key].
  ///
  /// Throws a [PreferenceNotEncodableError] when the codec gives `null` or
  /// something that is not JSON.
  String _encode(T value) => _jsonOf(value: value, encoded: _codec.encode(value));

  /// The JSON text of [encoded], what the codec made of [value].
  ///
  /// Throws a [PreferenceNotEncodableError] when [encoded] is `null` or
  /// not JSON.
  String _jsonOf({required T value, required Object? encoded}) {
    if (encoded == null) {
      throw _notEncodable(value: value, unsupported: null);
    }
    try {
      return jsonEncode(encoded);
    }
    // A value that is not JSON is only reported with this error.
    // ignore: avoid_catching_errors
    on JsonUnsupportedObjectError catch (error) {
      throw _notEncodable(value: value, unsupported: error.unsupportedObject);
    }
  }

  /// The error of [value], whose codec gave [unsupported] where JSON was
  /// expected.
  PreferenceNotEncodableError _notEncodable({required T value, required Object? unsupported}) =>
      PreferenceNotEncodableError(
        key: key,
        value: value,
        isEncrypted: isEncrypted,
        unsupportedType: unsupported?.runtimeType,
      );

  /// Whether [next] and [last] are equal or give the same JSON, so that two
  /// lists of the same items count as the same value.
  bool _isSame({required T next, required T last}) {
    if (isSameValue(next, last)) return true;
    if (next == null || last == null) return false;
    return isSameJson(_codec.encode(next), _codec.encode(last)) ?? _encode(next) == _encode(last);
  }

  static PreferenceKey _checked(String key) {
    if (key.trim().isEmpty) {
      throw PreferenceInvalidKeyError(key);
    }
    return PreferenceKey(key);
  }
}

/// The value a preference read from [json] in [store].
final class _CachedValue<T> {
  /// The store [json] was read from.
  final PreferencesStore store;

  /// The decoded JSON [value] was read from, `null` when nothing was kept.
  final Object? json;

  /// The value of the preference for [json].
  final T value;

  const _CachedValue({required this.store, required this.json, required this.value});

  /// Whether [value] is still the value of the preference.
  bool holds({required PreferencesStore store, required Object? json}) =>
      identical(this.store, store) && identical(this.json, json);
}

/// A read-only view of [_preference].
final class _PreferenceView<T> implements Observable<T> {
  final Preference<T> _preference;

  const _PreferenceView(this._preference);

  @override
  T get value => _preference.value;

  @override
  Stream<T> get stream => _preference.stream;
}
