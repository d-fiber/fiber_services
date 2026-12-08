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

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_cipher.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/preference/preference.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration_or_null.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';

enum _Theme { system, dark }

@immutable
final class _Profile {
  final String name;

  const _Profile(this.name);

  factory _Profile.fromJson(Object json) =>
      _Profile((json as Map<String, Object?>)['name']! as String);

  Map<String, Object?> toJson() => {'name': name};

  @override
  bool operator ==(Object other) => other is _Profile && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

/// A declaration and the [json] text that the same declaration in the API
/// of 1.0.0, such as `PreferenceString.nullable('k')` for
/// `PreferenceStringOrNull(key: 'k')`, kept for [value].
final class _Kept<T> {
  final String name;
  final String json;
  final T value;
  final Preference<T> Function({required bool encrypted}) declare;

  const _Kept({
    required this.name,
    required this.json,
    required this.value,
    required this.declare,
  });

  Preference<T> plain() => declare(encrypted: false);

  Preference<T> encrypted() => declare(encrypted: true);

  T read(Preference<T> preference) => preference.value;

  Future<bool> write(Preference<T> preference) => preference.set(value);
}

final List<_Kept<Object?>> _kept = [
  _Kept<bool>(
    name: 'PreferenceBoolean',
    json: 'true',
    value: true,
    declare: ({required encrypted}) =>
        PreferenceBoolean(key: 'k', encrypted: encrypted),
  ),
  _Kept<bool?>(
    name: 'PreferenceBooleanOrNull',
    json: 'false',
    value: false,
    declare: ({required encrypted}) =>
        PreferenceBooleanOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<int>(
    name: 'PreferenceInt',
    json: '-42',
    value: -42,
    declare: ({required encrypted}) =>
        PreferenceInt(key: 'k', encrypted: encrypted),
  ),
  _Kept<int?>(
    name: 'PreferenceIntOrNull',
    json: '1234',
    value: 1234,
    declare: ({required encrypted}) =>
        PreferenceIntOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<double>(
    name: 'PreferenceDouble',
    json: '0.1',
    value: 0.1,
    declare: ({required encrypted}) =>
        PreferenceDouble(key: 'k', encrypted: encrypted),
  ),
  _Kept<double?>(
    name: 'PreferenceDoubleOrNull',
    json: '"Infinity"',
    value: double.infinity,
    declare: ({required encrypted}) =>
        PreferenceDoubleOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<String>(
    name: 'PreferenceString',
    json: '"refresh-token"',
    value: 'refresh-token',
    declare: ({required encrypted}) =>
        PreferenceString(key: 'k', encrypted: encrypted),
  ),
  _Kept<String?>(
    name: 'PreferenceStringOrNull',
    json: '"/jobs/42"',
    value: '/jobs/42',
    declare: ({required encrypted}) =>
        PreferenceStringOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<List<String>>(
    name: 'PreferenceStringList',
    json: '["a","b"]',
    value: const ['a', 'b'],
    declare: ({required encrypted}) =>
        PreferenceStringList(key: 'k', encrypted: encrypted),
  ),
  _Kept<List<String>?>(
    name: 'PreferenceStringListOrNull',
    json: '[]',
    value: const [],
    declare: ({required encrypted}) =>
        PreferenceStringListOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<_Theme>(
    name: 'PreferenceEnumeration',
    json: '"dark"',
    value: _Theme.dark,
    declare: ({required encrypted}) => PreferenceEnumeration(
      key: 'k',
      defaultValue: _Theme.system,
      values: _Theme.values,
      encrypted: encrypted,
    ),
  ),
  _Kept<_Theme?>(
    name: 'PreferenceEnumerationOrNull',
    json: '"dark"',
    value: _Theme.dark,
    declare: ({required encrypted}) => PreferenceEnumerationOrNull(
      key: 'k',
      values: _Theme.values,
      encrypted: encrypted,
    ),
  ),
  _Kept<DateTime>(
    name: 'PreferenceDateTime',
    json: '"2024-02-29T08:30:00.000001Z"',
    value: DateTime.utc(2024, 2, 29, 8, 30, 0, 0, 1),
    declare: ({required encrypted}) => PreferenceDateTime(
      key: 'k',
      defaultValue: DateTime.utc(2000),
      encrypted: encrypted,
    ),
  ),
  _Kept<DateTime?>(
    name: 'PreferenceDateTimeOrNull',
    json: '"2024-02-29T08:30:00.000Z"',
    value: DateTime.utc(2024, 2, 29, 8, 30),
    declare: ({required encrypted}) =>
        PreferenceDateTimeOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<Duration>(
    name: 'PreferenceDuration',
    json: '433000000',
    value: const Duration(minutes: 7, seconds: 13),
    declare: ({required encrypted}) =>
        PreferenceDuration(key: 'k', encrypted: encrypted),
  ),
  _Kept<Duration?>(
    name: 'PreferenceDurationOrNull',
    json: '-5',
    value: const Duration(microseconds: -5),
    declare: ({required encrypted}) =>
        PreferenceDurationOrNull(key: 'k', encrypted: encrypted),
  ),
  _Kept<_Profile>(
    name: 'PreferenceObject',
    json: '{"name":"Ada"}',
    value: const _Profile('Ada'),
    declare: ({required encrypted}) => PreferenceObject(
      key: 'k',
      defaultValue: const _Profile(''),
      toJson: (profile) => profile.toJson(),
      fromJson: _Profile.fromJson,
      encrypted: encrypted,
    ),
  ),
  _Kept<_Profile?>(
    name: 'PreferenceObjectOrNull',
    json: '{"name":"Grace"}',
    value: const _Profile('Grace'),
    declare: ({required encrypted}) => PreferenceObjectOrNull(
      key: 'k',
      toJson: (profile) => profile.toJson(),
      fromJson: _Profile.fromJson,
      encrypted: encrypted,
    ),
  ),
];

void main() {
  late MemoryPreferencesStorage storage;
  late MemoryKeyStore keys;

  Future<void> start() => Preferences.initialize(storage: storage, keys: keys);

  setUp(() {
    storage = MemoryPreferencesStorage();
    keys = MemoryKeyStore();
  });

  tearDown(Preferences.dispose);

  group('a value kept by 1.0.0', () {
    for (final kept in _kept) {
      test('${kept.name} reads the plain text kept before', () async {
        // Arrange
        storage = MemoryPreferencesStorage({'k': kept.json});
        await start();

        // Act
        final value = kept.read(kept.plain());

        // Assert
        expect(value, kept.value);
      });

      test('${kept.name} keeps the plain text kept before', () async {
        // Arrange
        await start();

        // Act
        await kept.write(kept.plain());

        // Assert
        expect(storage.values, {'k': kept.json});
      });

      test('${kept.name} reads the encrypted text kept before', () async {
        // Arrange
        final secret = DatabaseKey.generate();
        keys.named(ValueVault.keyName).key = secret;
        final stored = ValueCipher(secret)
            .encrypt(key: const PreferenceKey('k'), json: kept.json);
        storage = MemoryPreferencesStorage({'k': stored});
        await start();

        // Act
        final value = kept.read(kept.encrypted());

        // Assert
        expect(value, kept.value);
        expect(Preferences.store.issues, isEmpty);
      });

      test('${kept.name} keeps an encrypted text that opens to the plain '
          'text kept before', () async {
        // Arrange
        await start();

        // Act
        await kept.write(kept.encrypted());

        // Assert
        final secret = keys.named(ValueVault.keyName).key!;
        final opened = ValueCipher(
          secret,
        ).decrypt(key: const PreferenceKey('k'), stored: storage.values['k']!);
        expect(storage.values['k'], startsWith(ValueCipher.prefix));
        expect(opened, kept.json);
      });
    }
  });
}
