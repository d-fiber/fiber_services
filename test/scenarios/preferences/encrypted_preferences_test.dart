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

import 'dart:convert';

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_cipher.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/preference.dart';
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
import 'package:sqlite3/sqlite3.dart' show sqlite3;

enum _Shade { white, midnightBlue }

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

/// A preference declared encrypted, the value a test sets, and a part of
/// its JSON that the stored text must not hold.
final class _RoundTrip<T> {
  final String name;
  final Preference<T> preference;
  final T value;
  final String secret;

  const _RoundTrip({
    required this.name,
    required this.preference,
    required this.value,
    required this.secret,
  });

  Future<bool> write() => preference.set(value);

  T read() => preference.value;
}

final List<_RoundTrip<Object?>> _roundTrips = [
  _RoundTrip<bool>(
    name: 'PreferenceBoolean',
    preference: PreferenceBoolean(key: 'agreed', encrypted: true),
    value: true,
    secret: 'true',
  ),
  _RoundTrip<int>(
    name: 'PreferenceInt',
    preference: PreferenceInt(key: 'pin', min: 0, encrypted: true),
    value: 987654321,
    secret: '987654321',
  ),
  _RoundTrip<double>(
    name: 'PreferenceDouble',
    preference: PreferenceDouble(key: 'balance', encrypted: true),
    value: 3.14159,
    secret: '3.14159',
  ),
  _RoundTrip<String>(
    name: 'PreferenceString',
    preference: PreferenceString(key: 'token', encrypted: true),
    value: 'Ada Lovelace',
    secret: 'Ada Lovelace',
  ),
  _RoundTrip<List<String>>(
    name: 'PreferenceStringList',
    preference: PreferenceStringList(key: 'codes', encrypted: true),
    value: const ['alpha beta', 'gamma delta'],
    secret: 'alpha beta',
  ),
  _RoundTrip<_Shade>(
    name: 'PreferenceEnumeration',
    preference: PreferenceEnumeration(
      key: 'shade',
      defaultValue: _Shade.white,
      values: _Shade.values,
      encrypted: true,
    ),
    value: _Shade.midnightBlue,
    secret: 'midnightBlue',
  ),
  _RoundTrip<DateTime>(
    name: 'PreferenceDateTime',
    preference: PreferenceDateTime(
      key: 'born',
      defaultValue: DateTime.utc(2000),
      encrypted: true,
    ),
    value: DateTime.utc(2031, 5, 6, 7, 8),
    secret: '2031-05-06',
  ),
  _RoundTrip<Duration>(
    name: 'PreferenceDuration',
    preference: PreferenceDuration(key: 'lock_after', encrypted: true),
    value: const Duration(minutes: 7, seconds: 13),
    secret: '433000000',
  ),
  _RoundTrip<_Profile>(
    name: 'PreferenceObject',
    preference: PreferenceObject(
      key: 'profile',
      defaultValue: const _Profile(''),
      toJson: (profile) => profile.toJson(),
      fromJson: _Profile.fromJson,
      encrypted: true,
    ),
    value: const _Profile('Grace Hopper'),
    secret: 'Grace Hopper',
  ),
  _RoundTrip<bool?>(
    name: 'PreferenceBooleanOrNull',
    preference: PreferenceBooleanOrNull(
      key: 'agreed_nullable',
      encrypted: true,
    ),
    value: false,
    secret: 'false',
  ),
  _RoundTrip<int?>(
    name: 'PreferenceIntOrNull',
    preference: PreferenceIntOrNull(key: 'pin_nullable', encrypted: true),
    value: 123456789,
    secret: '123456789',
  ),
  _RoundTrip<double?>(
    name: 'PreferenceDoubleOrNull',
    preference: PreferenceDoubleOrNull(
      key: 'balance_nullable',
      encrypted: true,
    ),
    value: 2.71828,
    secret: '2.71828',
  ),
  _RoundTrip<String?>(
    name: 'PreferenceStringOrNull',
    preference: PreferenceStringOrNull(key: 'name', encrypted: true),
    value: 'Ada Lovelace',
    secret: 'Ada Lovelace',
  ),
  _RoundTrip<List<String>?>(
    name: 'PreferenceStringListOrNull',
    preference: PreferenceStringListOrNull(
      key: 'codes_nullable',
      encrypted: true,
    ),
    value: const ['alpha beta'],
    secret: 'alpha beta',
  ),
  _RoundTrip<_Shade?>(
    name: 'PreferenceEnumerationOrNull',
    preference: PreferenceEnumerationOrNull(
      key: 'shade_nullable',
      values: _Shade.values,
      encrypted: true,
    ),
    value: _Shade.midnightBlue,
    secret: 'midnightBlue',
  ),
  _RoundTrip<DateTime?>(
    name: 'PreferenceDateTimeOrNull',
    preference: PreferenceDateTimeOrNull(key: 'born_nullable', encrypted: true),
    value: DateTime.utc(2031, 5, 6, 7, 8),
    secret: '2031-05-06',
  ),
  _RoundTrip<Duration?>(
    name: 'PreferenceDurationOrNull',
    preference: PreferenceDurationOrNull(key: 'lock_nullable', encrypted: true),
    value: const Duration(minutes: 7, seconds: 13),
    secret: '433000000',
  ),
  _RoundTrip<_Profile?>(
    name: 'PreferenceObjectOrNull',
    preference: PreferenceObjectOrNull(
      key: 'profile_nullable',
      toJson: (profile) => profile.toJson(),
      fromJson: _Profile.fromJson,
      encrypted: true,
    ),
    value: const _Profile('Grace Hopper'),
    secret: 'Grace Hopper',
  ),
];

void main() {
  late MemoryPreferencesStorage storage;
  late MemoryKeyStore keys;
  late MemoryKeyStore valueKeys;

  Future<void> start({bool encryptsValues = true}) => Preferences.initialize(
    storage: storage,
    keys: keys,
    encryptsValues: encryptsValues,
  );

  Future<void> restart({bool encryptsValues = true}) async {
    await Preferences.dispose();
    await start(encryptsValues: encryptsValues);
  }

  setUp(() {
    storage = MemoryPreferencesStorage();
    keys = MemoryKeyStore();
    valueKeys = keys.named(ValueVault.keyName);
  });

  tearDown(Preferences.dispose);

  group('every type', () {
    for (final roundTrip in _roundTrips) {
      test('${roundTrip.name} keeps its value encrypted and reads it back '
          'after a restart', () async {
        // Arrange
        await start();

        // Act
        final saved = await roundTrip.write();
        await restart();

        // Assert
        final stored = storage.values[roundTrip.preference.key]!;
        expect(saved, isTrue);
        expect(stored, startsWith(ValueCipher.prefix));
        expect(stored, isNot(contains(roundTrip.secret)));
        expect(roundTrip.preference.isEncrypted, isTrue);
        expect(roundTrip.read(), roundTrip.value);
        expect(Preferences.store.issues, isEmpty);
      });
    }

    test('the plain declarations stay plain', () {
      // Arrange
      final preferences = [
        PreferenceBoolean(key: 'a'),
        PreferenceStringOrNull(key: 'b'),
        PreferenceEnumeration(
          key: 'c',
          defaultValue: _Shade.white,
          values: _Shade.values,
        ),
      ];

      // Act
      final encrypted = preferences.where(
        (preference) => preference.isEncrypted,
      );

      // Assert
      expect(encrypted, isEmpty);
    });
  });

  group('reads and streams', () {
    test('a stream of an encrypted preference emits each value', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      final emitted = <String>[];
      final subscription = token.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      await token.set('first secret');
      await token.set('second secret');
      await pumpEventQueue();

      // Assert
      expect(emitted, ['', 'first secret', 'second secret']);
    });

    test('reset and a set of null delete an encrypted value', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      final name = PreferenceStringOrNull(key: 'name', encrypted: true);
      await token.set('secret');
      await name.set('Ada Lovelace');

      // Act
      await token.reset();
      await name.set(null);

      // Assert
      expect(storage.values, isEmpty);
      expect(token.value, '');
      expect(name.value, isNull);
    });

    test('a write of the same value keeps the stored text', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      await token.set('secret');
      final before = storage.values['token'];

      // Act
      final saved = await token.set('secret');

      // Assert
      expect(saved, isTrue);
      expect(storage.values['token'], before);
    });
  });

  group('a value that is not JSON', () {
    test('an encrypted preference refuses it without telling the value in '
        'its error', () async {
      // Arrange
      await start();
      final session = PreferenceObjectOrNull<String>(
        key: 'session',
        toJson: (token) => {'token': token, 'at': DateTime(2020)},
        fromJson: (json) => '$json',
        encrypted: true,
      );

      // Act
      final saved = session.set('token-4242');

      // Assert
      await expectLater(
        saved,
        throwsA(
          isA<PreferenceNotEncodableError>()
              .having((error) => '$error', 'message', contains('session'))
              .having(
                (error) => '$error',
                'message',
                isNot(contains('token-4242')),
              )
              .having((error) => error.valueType, 'valueType', String),
        ),
      );
      expect(storage.values, isEmpty);
    });
  });

  group('the key', () {
    test('the values are encrypted with a key of their own', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);

      // Act
      await token.set('secret');

      // Assert
      expect(valueKeys.key, isNotNull);
      expect(valueKeys.key, isNot(keys.key));
    });

    test('a store without encrypted preferences never reads the key', () async {
      // Arrange
      valueKeys.refuses = true;
      await start();
      final theme = PreferenceString(key: 'theme');

      // Act
      final saved = await theme.set('dark');

      // Assert
      expect(saved, isTrue);
      expect(storage.values, {'theme': '"dark"'});
    });
  });

  group('swapped and damaged rows', () {
    test(
      'two rows swapped read their default values and are kept aside',
      () async {
        // Arrange
        await start();
        await PreferenceString(key: 'pin', encrypted: true).set('1234');
        await PreferenceString(key: 'token', encrypted: true).set('abcd');
        await Preferences.dispose();
        final pin = storage.values['pin']!;
        final token = storage.values['token']!;
        storage = MemoryPreferencesStorage({'pin': token, 'token': pin});

        // Act
        await start();

        // Assert
        expect(PreferenceString(key: 'pin', encrypted: true).value, '');
        expect(PreferenceString(key: 'token', encrypted: true).value, '');
        expect(
          Preferences.store.issues,
          everyElement(isA<PreferenceValueRejected>()),
        );
        expect(Preferences.store.issues, hasLength(2));
        expect(storage.values, {'pin': token, 'token': pin});
      },
    );

    test('a damaged row reads its default value and is reported', () async {
      // Arrange
      await start();
      await PreferenceInt(key: 'pin', encrypted: true).set(1234);
      await PreferenceInt(key: 'launches').set(3);
      await Preferences.dispose();
      final bytes = base64Url.decode(
        storage.values['pin']!.substring(ValueCipher.prefix.length),
      );
      bytes[14] ^= 1;
      storage = MemoryPreferencesStorage({
        ...storage.values,
        'pin': '${ValueCipher.prefix}${base64Url.encode(bytes)}',
      });

      // Act
      await start();

      // Assert
      final issue = Preferences.store.issues.single;
      expect(PreferenceInt(key: 'pin', encrypted: true).value, 0);
      expect(PreferenceInt(key: 'launches').value, 3);
      expect(issue, isA<PreferenceValueRejected>());
      expect((issue as PreferenceValueRejected).key, 'pin');
      expect(storage.values.keys, unorderedEquals(['pin', 'launches']));
    });
  });

  group('a lost key', () {
    test(
      'the encrypted values read their default and are kept aside',
      () async {
        // Arrange
        await start();
        await PreferenceString(key: 'token', encrypted: true).set('secret');
        await PreferenceString(key: 'theme').set('dark');
        await Preferences.dispose();
        final kept = storage.values['token'];
        valueKeys.key = null;

        // Act
        await start();

        // Assert
        final issue = Preferences.store.issues.single;
        expect(PreferenceString(key: 'token', encrypted: true).value, '');
        expect(PreferenceString(key: 'theme').value, 'dark');
        expect(issue, isA<PreferenceValueKeyLost>());
        expect((issue as PreferenceValueKeyLost).keys, {'token'});
        expect(storage.values, {'token': kept, 'theme': '"dark"'});
        expect(valueKeys.key, isNull);
      },
    );

    test('the values read again when the key comes back', () async {
      // Arrange
      await start();
      await PreferenceString(key: 'token', encrypted: true).set('secret');
      await Preferences.dispose();
      final key = valueKeys.key;
      valueKeys.key = null;
      await start();
      final whileLost = PreferenceString(key: 'token', encrypted: true).value;
      valueKeys.key = key;

      // Act
      await restart();

      // Assert
      expect(whileLost, '');
      expect(PreferenceString(key: 'token', encrypted: true).value, 'secret');
      expect(Preferences.store.issues, isEmpty);
    });

    test('the old values are dropped one at a time, never at once', () async {
      // Arrange
      await start();
      await PreferenceString(key: 'token', encrypted: true).set('secret');
      await PreferenceInt(key: 'pin', encrypted: true).set(1234);
      await Preferences.dispose();
      valueKeys.key = null;
      await start();

      // Act
      await PreferenceString(key: 'token', encrypted: true).set('new');
      await restart();

      // Assert
      final issue = Preferences.store.issues.single;
      expect(PreferenceString(key: 'token', encrypted: true).value, 'new');
      expect(PreferenceInt(key: 'pin', encrypted: true).value, 0);
      expect(issue, isA<PreferenceValueRejected>());
      expect((issue as PreferenceValueRejected).key, 'pin');
      expect(storage.values.keys, unorderedEquals(['token', 'pin']));
      await PreferenceInt(key: 'pin', encrypted: true).reset();
      expect(storage.values.keys, ['token']);
    });

    test('a new key encrypts the next values', () async {
      // Arrange
      await start();
      await PreferenceString(key: 'token', encrypted: true).set('old secret');
      await Preferences.dispose();
      valueKeys.key = null;
      await start();

      // Act
      await PreferenceString(key: 'token', encrypted: true).set('new secret');
      await restart();

      // Assert
      expect(
        PreferenceString(key: 'token', encrypted: true).value,
        'new secret',
      );
      expect(Preferences.store.issues, isEmpty);
    });
  });

  group('a key store that refuses the key', () {
    test('the values are kept and come back once it gives the key', () async {
      // Arrange
      await start();
      await PreferenceString(key: 'token', encrypted: true).set('secret');
      await Preferences.dispose();
      valueKeys.refuses = true;
      await start();
      final whileRefused = PreferenceString(
        key: 'token',
        encrypted: true,
      ).value;
      final issue = Preferences.store.issues.single;
      valueKeys.refuses = false;

      // Act
      await restart();

      // Assert
      expect(whileRefused, '');
      expect(issue, isA<PreferenceValueKeyUnavailable>());
      expect(PreferenceString(key: 'token', encrypted: true).value, 'secret');
    });

    test('a write of an encrypted preference returns false', () async {
      // Arrange
      valueKeys.refuses = true;
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);

      // Act
      final saved = await token.set('secret');

      // Assert
      expect(saved, isFalse);
      expect(token.value, '');
      expect(storage.values, isEmpty);
    });
  });

  group('a declaration changed between two versions', () {
    test('a plain value is encrypted at the first read', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'name': '"Ada Lovelace"'});
      await start();
      final name = PreferenceStringOrNull(key: 'name', encrypted: true);

      // Act
      final read = name.value;
      await pumpEventQueue();

      // Assert
      expect(read, 'Ada Lovelace');
      expect(storage.values['name'], startsWith(ValueCipher.prefix));
      await restart();
      expect(name.value, 'Ada Lovelace');
    });

    test(
      'an encrypted value is written plain again at the first read',
      () async {
        // Arrange
        await start();
        await PreferenceStringOrNull(
          key: 'name',
          encrypted: true,
        ).set('Ada Lovelace');
        await restart();
        final name = PreferenceStringOrNull(key: 'name');

        // Act
        final read = name.value;
        await pumpEventQueue();

        // Assert
        expect(read, 'Ada Lovelace');
        expect(storage.values['name'], '"Ada Lovelace"');
      },
    );

    test('the migration emits nothing to the streams', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'launches': '7'});
      await start();
      final launches = PreferenceInt(key: 'launches', encrypted: true);
      final emitted = <int>[];
      final subscription = launches.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      await pumpEventQueue();

      // Assert
      expect(emitted, [7]);
      expect(storage.values['launches'], startsWith(ValueCipher.prefix));
    });

    test('a plain and an encrypted preference cannot share a key', () async {
      // Arrange
      await start();
      PreferenceString(key: 'token').value;

      // Act
      String read() => PreferenceString(key: 'token', encrypted: true).value;

      // Assert
      expect(read, throwsA(isA<PreferenceEncryptionConflictError>()));
    });
  });

  group('on the web', () {
    test('an encrypted preference is kept as plain JSON', () async {
      // Arrange
      valueKeys.refuses = true;
      await start(encryptsValues: false);
      final token = PreferenceString(key: 'token', encrypted: true);

      // Act
      final saved = await token.set('secret');
      await restart(encryptsValues: false);

      // Assert
      expect(saved, isTrue);
      expect(storage.values, {'token': '"secret"'});
      expect(token.value, 'secret');
      expect(Preferences.store.issues, isEmpty);
    });

    test('a plain value of an encrypted preference stays plain', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'token': '"secret"'});
      await start(encryptsValues: false);

      // Act
      final read = PreferenceString(key: 'token', encrypted: true).value;
      await pumpEventQueue();

      // Assert
      expect(read, 'secret');
      expect(storage.values, {'token': '"secret"'});
      expect(valueKeys.key, isNull);
    });
  });

  group('the database of the database package', () {
    test('the table keeps the encrypted text, never the value', () async {
      // Arrange
      final database = sqlite3.openInMemory();
      await Preferences.initialize(database: database, keys: keys);
      final token = PreferenceString(key: 'token', encrypted: true);

      // Act
      await token.set('correct horse battery staple');

      // Assert
      final rows = database.select(
        'SELECT value FROM preferences_values WHERE key = ?',
        ['token'],
      );
      final stored = rows.single['value'] as String;
      expect(stored, startsWith(ValueCipher.prefix));
      expect(stored, isNot(contains('horse')));
      expect(token.value, 'correct horse battery staple');
    });
  });

  group('performance', () {
    test(
      'a thousand encrypted writes complete within a generous budget',
      () async {
        // Arrange
        await start();
        final count = PreferenceInt(key: 'count', encrypted: true);
        final watch = Stopwatch()..start();

        // Act
        for (var index = 0; index < 1000; index++) {
          await count.update((value) => value + 1);
        }

        // Assert
        watch.stop();
        expect(count.value, 1000);
        expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
      },
    );

    test('a thousand encrypted values load within a generous budget', () async {
      // Arrange
      await start();
      for (var index = 0; index < 1000; index++) {
        await PreferenceString(
          key: 'token_$index',
          encrypted: true,
        ).set('secret $index');
      }
      await Preferences.dispose();
      final watch = Stopwatch()..start();

      // Act
      await start();

      // Assert
      watch.stop();
      expect(
        PreferenceString(key: 'token_999', encrypted: true).value,
        'secret 999',
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });
}
