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

import 'package:fiber_services/src/preferences/preference/preference_key.dart';

/// A mistake in the declaration or the use of the preferences, which the app
/// has to fix: each one says what to write.
///
/// It is an [Error], not an exception: no screen can recover from it, and
/// the message is for the developer who builds the app.
///
/// The errors of the database itself, such as an app built without the
/// encrypted database, are `DatabaseSetupError`s, which
/// `Preferences.initialize()` throws as they are.
sealed class PreferenceSetupError extends Error {
  /// The name of the error, as its class is named, readable in a release
  /// build too.
  String get name;

  /// What went wrong, and how to fix it.
  String get message;

  @override
  String toString() => '$name: $message';
}

/// A preference was read or written before `Preferences.initialize()` loaded
/// the preferences, or after `Preferences.dispose()` released them.
final class PreferencesNotInitializedError extends PreferenceSetupError {
  /// The error of a preference used while no preferences are loaded.
  PreferencesNotInitializedError();

  @override
  String get name => 'PreferencesNotInitializedError';

  @override
  String get message =>
      'The preferences are not loaded: await FiberServices.initialize() in '
      'main before runApp, or, in a test, await '
      'Preferences.initialize(storage: MemoryPreferencesStorage()).';
}

/// A preference was declared with a key that is empty or only white space.
final class PreferenceInvalidKeyError extends PreferenceSetupError {
  /// The text the preference was declared with as its key.
  final String text;

  /// The error of a preference declared with the key [text].
  PreferenceInvalidKeyError(this.text);

  @override
  String get name => 'PreferenceInvalidKeyError';

  @override
  String get message =>
      'The key "$text" is empty: give each preference a key of its own, '
      "such as PreferenceBoolean(key: 'legal_conditions_accepted').";
}

/// Two preferences of different types were declared with the same key, so
/// one of them would read what the other one wrote.
final class PreferenceKeyConflictError extends PreferenceSetupError {
  /// The key both preferences were declared with.
  final PreferenceKey key;

  /// The type of the preference read first with [key].
  final Type first;

  /// The type of the preference read after it with the same [key].
  final Type second;

  /// The error of a preference of type [second] read with [key], which a
  /// preference of type [first] already uses.
  PreferenceKeyConflictError({required this.key, required this.first, required this.second});

  @override
  String get name => 'PreferenceKeyConflictError';

  @override
  String get message =>
      'The key "$key" is used by a $first and by a $second: give each '
      'preference a key of its own.';
}

/// Two preferences were declared with the same key, one of them encrypted
/// and the other one not, so one of them would keep in plain text what the
/// other one encrypts.
final class PreferenceEncryptionConflictError extends PreferenceSetupError {
  /// The key both preferences were declared with.
  final PreferenceKey key;

  /// The error of the preferences declared with [key].
  PreferenceEncryptionConflictError(this.key);

  @override
  String get name => 'PreferenceEncryptionConflictError';

  @override
  String get message =>
      'The key "$key" is used by an encrypted preference and by a plain '
      'one: declare both with encrypted, or give each a key of its own.';
}

/// A value of a preference that its codec does not turn into JSON, most
/// often a `toJson` of `PreferenceObject` that gives `null` or an object
/// that is not a `Map`, a `List`, a `String`, a `num` or a `bool`.
///
/// The value would read back as no value, or could not be kept at all.
///
/// The message shows the value of a plain preference, to help find the
/// mistake. The value of an encrypted preference is a secret, so neither
/// the message nor the fields hold it: only its key and its type, which
/// keeps the error safe to write to the logs or to a crash report.
final class PreferenceNotEncodableError extends PreferenceSetupError {
  /// The key of the preference.
  final PreferenceKey key;

  /// The type of the value that was set.
  final Type valueType;

  /// Whether the preference keeps its value encrypted, so that the value is
  /// left out of this error.
  final bool isEncrypted;

  /// The type of the part that is not JSON, `null` when the codec gave
  /// `null`.
  final Type? unsupportedType;

  /// The value as text for the message, `null` for an encrypted preference.
  final String? _shownValue;

  /// The error of [value], set on the preference of [key], whose codec gave
  /// a part of type [unsupportedType], `null` when it gave `null`.
  ///
  /// [value] is only kept as text, for the message, when [isEncrypted] is
  /// `false`.
  PreferenceNotEncodableError({
    required this.key,
    required Object? value,
    required this.isEncrypted,
    required this.unsupportedType,
  }) : valueType = value.runtimeType,
       _shownValue = isEncrypted ? null : '$value';

  @override
  String get name => 'PreferenceNotEncodableError';

  @override
  String get message =>
      '${_subject()} is not JSON: its codec gave '
      '${unsupportedType == null ? 'null' : 'a $unsupportedType'}. Make its '
      'toJson return a Map, a List, a String, a num or a bool, made of the '
      'same.';

  /// The value as the message names it: shown for a plain preference, only
  /// by its type for an encrypted one.
  String _subject() => switch (_shownValue) {
    final shown? => 'The value $shown of the preference "$key"',
    null => 'A value of type $valueType of the encrypted preference "$key"',
  };
}

/// A `PreferenceObject` or a `PreferenceObjectOrNull` was read or written
/// while the `toJson` and the `fromJson` of its type are not registered.
///
/// The generated `FiberServices.initialize()` registers them for every such
/// preference the build found: the preference was used before it, from a
/// test that loaded the preferences alone, or the build did not run since
/// the preference was added.
final class PreferenceCodecMissingError extends PreferenceSetupError {
  /// The key of the preference.
  final PreferenceKey key;

  /// The type the preference keeps.
  final Type type;

  /// The error of the preference of [key], which keeps a [type].
  PreferenceCodecMissingError({required this.key, required this.type});

  @override
  String get name => 'PreferenceCodecMissingError';

  @override
  String get message =>
      'The preference "$key" keeps a $type, whose fromJson and toJson are not registered: run the build '
      '(dart run fiber_services:build), then start the app with FiberServices.initialize(), or a test with '
      'FiberServices.startForTest(), which register them.';
}

/// A preference was declared with bounds that no value fits: a `min`
/// greater than its `max`, a bound that is not a number, or a default value
/// out of its bounds.
final class PreferenceInvalidBoundsError extends PreferenceSetupError {
  /// The key of the preference.
  final PreferenceKey key;

  /// The smallest value it was declared with, `null` for no bound.
  final num? min;

  /// The largest value it was declared with, `null` for no bound.
  final num? max;

  /// The default value it was declared with.
  final num defaultValue;

  /// The error of the preference of [key], declared with [min], [max] and
  /// [defaultValue].
  PreferenceInvalidBoundsError({required this.key, required this.min, required this.max, required this.defaultValue});

  @override
  String get name => 'PreferenceInvalidBoundsError';

  @override
  String get message =>
      'The preference "$key" is declared with min: $min, max: $max and '
      'defaultValue: $defaultValue: give a min not greater than max, both '
      'numbers, and a defaultValue between them.';
}

/// A `PreferenceEnumeration` was declared without values, or with a default
/// value that is not among its values.
final class PreferenceInvalidValuesError extends PreferenceSetupError {
  /// The key of the preference.
  final PreferenceKey key;

  /// The values it was declared with.
  final List<Enum> values;

  /// The default value it was declared with, `null` for a nullable
  /// preference.
  final Enum? defaultValue;

  /// The error of the preference of [key], declared with [values] and
  /// [defaultValue], `null` for a nullable preference.
  PreferenceInvalidValuesError({required this.key, required this.values, required this.defaultValue});

  @override
  String get name => 'PreferenceInvalidValuesError';

  @override
  String get message => values.isEmpty
      ? 'The preference "$key" is declared with no value: give it the values '
            'of its enum, such as ThemeMode.values.'
      : 'The preference "$key" is declared with the default value '
            '$defaultValue, which is not among its values $values: add it to '
            'the values, or choose one of them.';
}

/// An `int` set on the web beyond what a browser keeps exactly, from
/// -(2^53 - 1) to 2^53 - 1.
///
/// A browser holds every number as a `double`, so a larger `int` would be
/// kept rounded, and read back as another number. It is thrown by `set` and
/// `update`, before anything is written, rather than lose the value
/// silently. On a phone or a desktop an `int` keeps its 64 bits, and this
/// error never happens.
///
/// Keep such a number as a `String`, such as an id from a server:
///
/// ```dart
/// final PreferenceStringOrNull _orderId = PreferenceStringOrNull(key: 'order_id');
/// await _orderId.set('$id');
/// ```
final class PreferenceIntPrecisionError extends PreferenceSetupError {
  /// The largest `int` a browser keeps exactly, 2^53 - 1.
  static const int maxSafe = 9007199254740991;

  /// The smallest `int` a browser keeps exactly, -(2^53 - 1).
  static const int minSafe = -maxSafe;

  /// The key of the preference.
  final PreferenceKey key;

  /// Whether the preference keeps its value encrypted, so that the value is
  /// left out of this error.
  final bool isEncrypted;

  /// The value as text for the message, `null` for an encrypted preference.
  final String? _shownValue;

  /// The error of [value], set on the preference of [key].
  ///
  /// [value] is only kept as text, for the message, when [isEncrypted] is
  /// `false`.
  PreferenceIntPrecisionError({required this.key, required int value, required this.isEncrypted})
    : _shownValue = isEncrypted ? null : '$value';

  @override
  String get name => 'PreferenceIntPrecisionError';

  @override
  String get message =>
      '${_subject()} is beyond ±$maxSafe (2^53 - 1), the largest int a '
      'browser keeps exactly: on the web it would read back rounded. Keep '
      'it within that range, or keep it as a String.';

  /// The value as the message names it: shown for a plain preference, left
  /// out for an encrypted one.
  String _subject() => switch (_shownValue) {
    final shown? => 'The value $shown of the preference "$key"',
    null => 'The value of the encrypted preference "$key"',
  };
}
