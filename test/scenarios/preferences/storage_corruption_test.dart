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
import 'dart:typed_data';

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_cipher.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/macs/poly1305.dart';
import 'package:pointycastle/stream/chacha20poly1305.dart';
import 'package:pointycastle/stream/chacha7539.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

/// [json] encrypted as 1.0.0 wrote it, without padding.
String _encryptUnpadded({
  required DatabaseKey secret,
  required String key,
  required String json,
}) {
  final nonce = Uint8List(12)..[0] = 7;
  final engine = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305())
    ..init(
      true,
      AEADParameters(
        KeyParameter(
          Uint8List.fromList([
            for (var index = 0; index < secret.hex.length; index += 2)
              int.parse(secret.hex.substring(index, index + 2), radix: 16),
          ]),
        ),
        128,
        nonce,
        utf8.encode(key),
      ),
    );
  final input = utf8.encode(json);
  final output = Uint8List(engine.getOutputSize(input.length));
  final written = engine.processBytes(input, 0, input.length, output, 0);
  engine.doFinal(output, written);
  return '${ValueCipher.prefix}${base64Url.encode([...nonce, ...output])}';
}

/// [stored] with the byte at [index] of its payload changed.
String _flip({required String stored, required int index}) {
  final bytes = base64Url.decode(stored.substring(ValueCipher.prefix.length));
  bytes[index] ^= 0x01;
  return '${ValueCipher.prefix}${base64Url.encode(bytes)}';
}

void main() {
  late MemoryPreferencesStorage storage;
  late MemoryKeyStore keys;
  late MemoryKeyStore valueKeys;

  Future<void> start() => Preferences.initialize(storage: storage, keys: keys);

  Future<void> restart() async {
    await Preferences.dispose();
    await start();
  }

  setUp(() {
    storage = MemoryPreferencesStorage();
    keys = MemoryKeyStore();
    valueKeys = keys.named(ValueVault.keyName);
  });

  tearDown(Preferences.dispose);

  group('rows that cannot be read', () {
    test('a row that is not JSON is deleted by a reset', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'count': '{oops', 'other': '1'});
      await start();
      final count = PreferenceInt(key: 'count');

      // Act
      final saved = await count.reset();

      // Assert
      expect(saved, isTrue);
      expect(storage.values, {'other': '1'});
    });

    test('a row that is not JSON alone is deleted by a clear', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'count': '{oops'});
      await start();

      // Act
      await Preferences.store.clear();

      // Assert
      expect(storage.values, isEmpty);
    });

    test(
      'a set of the default value replaces a row that is not JSON',
      () async {
        // Arrange
        storage = MemoryPreferencesStorage({'count': 'NaN-ish'});
        await start();
        final count = PreferenceInt(key: 'count', defaultValue: 4);

        // Act
        await count.set(4);

        // Assert
        expect(storage.values, {'count': '4'});
      },
    );

    test('a set of the value read replaces a value of another type', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'flag': '1'});
      await start();
      final flag = PreferenceBoolean(key: 'flag');

      // Act
      await flag.set(false);
      await restart();

      // Assert
      expect(storage.values, {'flag': 'false'});
      expect(flag.value, isFalse);
    });

    test(
      'a set of the bound read replaces a value kept out of the bounds',
      () async {
        // Arrange
        storage = MemoryPreferencesStorage({'level': '50'});
        await start();
        final level = PreferenceInt(key: 'level', max: 10);

        // Act
        await level.set(10);

        // Assert
        expect(storage.values, {'level': '10'});
      },
    );

    test('a JSON null row is deleted by a reset', () async {
      // Arrange
      storage = MemoryPreferencesStorage({'name': 'null'});
      await start();

      // Act
      await PreferenceStringOrNull(key: 'name').reset();

      // Assert
      expect(storage.values, isEmpty);
    });

    test('a JSON nested a million times deep loads without failing', () async {
      // Arrange
      storage = MemoryPreferencesStorage({
        'deep': '${'[' * 1000000}${']' * 1000000}',
        'count': '3',
      });

      // Act
      await start();

      // Assert
      expect(PreferenceInt(key: 'count').value, 3);
      expect(PreferenceString(key: 'deep').value, '');
    });
  });

  group('encrypted rows that cannot be read', () {
    test('a truncated text is rejected alone and kept, never thrown', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      final pin = PreferenceString(key: 'pin', encrypted: true);
      await token.set('secret token');
      await pin.set('1234');
      final stored = storage.values['token']!;
      await Preferences.dispose();
      storage = MemoryPreferencesStorage({
        ...storage.values,
        'token': stored.substring(0, stored.length - 5),
      });

      // Act
      await start();

      // Assert
      expect(token.value, '');
      expect(pin.value, '1234');
      expect(Preferences.store.issues.single, isA<PreferenceValueRejected>());
      expect(storage.values['token'], stored.substring(0, stored.length - 5));
    });

    for (final damaged in <String, String>{
      'the prefix alone': ValueCipher.prefix,
      'a payload shorter than a nonce': '${ValueCipher.prefix}AAAA',
      'a payload of a nonce and no tag':
          '${ValueCipher.prefix}'
          '${base64Url.encode(List.filled(12, 0))}',
      'a payload that is not base64': '${ValueCipher.prefix}%%%%',
      'an unknown version': 'encrypted:v2:AAAA',
    }.entries) {
      test('${damaged.key} is reported or ignored, never thrown', () async {
        // Arrange
        valueKeys.key = DatabaseKey.generate();
        storage = MemoryPreferencesStorage({
          'token': damaged.value,
          'other': '1',
        });

        // Act
        await start();

        // Assert
        expect(PreferenceString(key: 'token', encrypted: true).value, '');
        expect(PreferenceInt(key: 'other').value, 1);
        for (final issue in Preferences.store.issues) {
          expect(issue.toString(), isNot(contains(damaged.value)));
        }
      });
    }

    test('one bit flipped anywhere in the payload is rejected', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      await token.set('secret');
      final stored = storage.values['token']!;
      final length = base64Url
          .decode(stored.substring(ValueCipher.prefix.length))
          .length;
      final cipher = ValueCipher(valueKeys.key!);

      // Act
      final opened = [
        for (var index = 0; index < length; index++)
          cipher.decrypt(
            key: const PreferenceKey('token'),
            stored: _flip(stored: stored, index: index),
          ),
      ];

      // Assert
      expect(opened, everyElement(isNull));
    });

    test('values read with a rotated key are all rejected, and the next '
        'write uses the new key', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      await token.set('old');
      await Preferences.dispose();
      valueKeys.key = DatabaseKey.generate();

      // Act
      await start();
      final saved = await token.set('new');
      await restart();

      // Assert
      expect(saved, isTrue);
      expect(token.value, 'new');
      expect(Preferences.store.issues, isEmpty);
    });

    test('an encrypted value read by a plain declaration is saved plain '
        'again', () async {
      // Arrange
      await start();
      await PreferenceString(key: 'name', encrypted: true).set('Ada');
      await Preferences.dispose();

      // Act
      await start();
      final name = PreferenceString(key: 'name');
      final read = name.value;
      await restart();

      // Assert
      expect(read, 'Ada');
      expect(storage.values['name'], '"Ada"');
      expect(name.value, 'Ada');
    });

    test(
      'a value kept while the key store refuses is deleted by a reset',
      () async {
        // Arrange
        await start();
        final token = PreferenceString(key: 'token', encrypted: true);
        await token.set('secret');
        await Preferences.dispose();
        valueKeys.refuses = true;
        await start();

        // Act
        final saved = await token.reset();
        valueKeys.refuses = false;
        await restart();

        // Assert
        expect(saved, isTrue);
        expect(token.value, '');
        expect(storage.values, isEmpty);
      },
    );

    test(
      'values kept while the key store refuses are deleted by a clear',
      () async {
        // Arrange
        await start();
        await PreferenceString(key: 'token', encrypted: true).set('secret');
        await Preferences.dispose();
        valueKeys.refuses = true;
        await start();

        // Act
        final cleared = await Preferences.store.clear();

        // Assert
        expect(cleared, isTrue);
        expect(storage.values, isEmpty);
      },
    );

    test('a value kept while the key store refuses is replaced by a set once '
        'the key store gives the key', () async {
      // Arrange
      await start();
      final token = PreferenceString(key: 'token', encrypted: true);
      await token.set('old');
      await Preferences.dispose();
      valueKeys.refuses = true;
      await start();
      valueKeys.refuses = false;

      // Act
      final saved = await token.set('new');
      await restart();

      // Assert
      expect(saved, isTrue);
      expect(token.value, 'new');
    });

    test(
      'every issue tells its message without throwing, whatever its keys',
      () {
        // Arrange
        final strange = {
          const PreferenceKey(''),
          const PreferenceKey('\u0000'),
          const PreferenceKey('\uD800'),
          PreferenceKey('k' * 10000),
        };
        final issues = <PreferenceEncryptionIssue>[
          PreferenceValueKeyLost(strange),
          PreferenceValueKeyUnavailable(keys: strange, cause: Object()),
          PreferenceValueKeyUnavailable(keys: const {}, cause: _Throwing()),
          PreferenceValueRejected(PreferenceKey(String.fromCharCode(0x202E))),
        ];

        // Act
        final texts = [for (final issue in issues) issue.toString()];

        // Assert
        expect(texts, everyElement(isNotEmpty));
      },
    );
  });

  group('the cipher', () {
    test('a thousand encryptions of one value are all different', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());

      // Act
      final texts = {
        for (var i = 0; i < 1000; i++)
          cipher.encrypt(key: const PreferenceKey('flag'), json: 'true'),
      };

      // Assert
      expect(texts, hasLength(1000));
    });

    test('a true and a false give texts of the same length', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());

      // Act
      final yes = cipher.encrypt(key: const PreferenceKey('f'), json: 'true');
      final no = cipher.encrypt(key: const PreferenceKey('f'), json: 'false');

      // Assert
      expect(yes.length, no.length);
    });

    test('pins of four and of eight digits give texts of the same length', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());

      // Act
      final short = cipher.encrypt(key: const PreferenceKey('p'), json: '1234');
      final long = cipher.encrypt(
        key: const PreferenceKey('p'),
        json: '12345678',
      );

      // Assert
      expect(short.length, long.length);
    });

    test('a padded value opens to its JSON exactly', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());
      const json = '"ends with spaces   "';

      // Act
      final opened = cipher.decrypt(
        key: const PreferenceKey('k'),
        stored: cipher.encrypt(key: const PreferenceKey('k'), json: json),
      );

      // Assert
      expect(opened, json);
    });

    test('a text written without padding by 1.0.0 still opens', () {
      // Arrange
      final secret = DatabaseKey.generate();
      final cipher = ValueCipher(secret);
      final unpadded = _encryptUnpadded(
        secret: secret,
        key: 'k',
        json: '"Ada"',
      );

      // Act
      final opened = cipher.decrypt(
        key: const PreferenceKey('k'),
        stored: unpadded,
      );

      // Assert
      expect(opened, '"Ada"');
    });

    test('a value of every length up to two blocks opens back', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());
      final texts = [for (var n = 0; n < 70; n++) jsonEncode('x' * n)];

      // Act
      final opened = [
        for (final json in texts)
          cipher.decrypt(
            key: const PreferenceKey('k'),
            stored: cipher.encrypt(key: const PreferenceKey('k'), json: json),
          ),
      ];

      // Assert
      expect(opened, texts);
    });
  });

  group('the database underneath', () {
    test('keys that look like SQL, very long or outside ASCII are kept as '
        'they are', () async {
      // Arrange
      final database = sqlite3.openInMemory();
      final lease = await Database.open(
        module: const _KeepOpenModule(),
        database: database,
        keys: MemoryKeyStore(),
      );
      addTearDown(lease.release);
      await Preferences.initialize(database: database, keys: keys);
      final strange = [
        "'); DROP TABLE preferences_values; --",
        'k' * 20000,
        'clé 🔑 مفتاح',
        'preferences.value_key',
        'sqlite_master',
        '\u0000',
      ];

      // Act
      for (final key in strange) {
        await PreferenceString(key: key).set('value of ${key.length}');
      }
      await Preferences.dispose();
      await Preferences.initialize(database: database, keys: keys);

      // Assert
      expect(
        [for (final key in strange) PreferenceString(key: key).value],
        [for (final key in strange) 'value of ${key.length}'],
      );
    });

    test(
      'a write after the database was closed underneath returns false',
      () async {
        // Arrange
        final database = sqlite3.openInMemory();
        await Preferences.initialize(database: database, keys: keys);
        final count = PreferenceInt(key: 'count');
        await count.set(1);
        database.close();

        // Act
        final saved = await count.set(2);

        // Assert
        expect(saved, isFalse);
        expect(count.value, 1);
      },
    );
  });

  group('the lifecycle of one value', () {
    test(
      'a reset of a key never kept writes nothing and returns true',
      () async {
        // Arrange
        await start();

        // Act
        final saved = await PreferenceInt(key: 'never').reset();

        // Assert
        expect(saved, isTrue);
        expect(storage.values, isEmpty);
      },
    );

    test('a set of the default value keeps it once a value is kept', () async {
      // Arrange
      await start();
      final count = PreferenceInt(key: 'count');
      await count.set(1);

      // Act
      await count.set(0);

      // Assert
      expect(count.isStored, isTrue);
      expect(storage.values, {'count': '0'});
    });

    test(
      'a clear of an empty store reaches no storage and returns true',
      () async {
        // Arrange
        await start();

        // Act
        final cleared = await Preferences.store.clear();

        // Assert
        expect(cleared, isTrue);
      },
    );
  });
}

/// A module without tables, whose lease keeps the database open across a
/// release of the preferences.
final class _KeepOpenModule extends DatabaseModule {
  const _KeepOpenModule();

  @override
  ModuleName get name => ModuleName('keep_open');

  @override
  List<DatabaseMigration> get migrations => const [];
}

/// A cause whose text throws, as a broken error of a plugin would.
final class _Throwing {
  @override
  String toString() => throw StateError('no text');
}
