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
import 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_cipher.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:flutter_test/flutter_test.dart';

/// No wait between two reads of the key, so that a test runs at once.
const List<Duration> _noWait = [Duration.zero, Duration.zero];

/// A key store that throws [failures] times, then has no key [absences]
/// times, before it gives [key].
final class _FlakyKeyStore implements DatabaseKeyStore {
  final DatabaseKey key;
  int failures;
  int absences;
  int reads = 0;

  _FlakyKeyStore({required this.key, this.failures = 0, this.absences = 0});

  @override
  Future<DatabaseKey?> read() async {
    reads++;
    if (failures > 0) {
      failures--;
      throw StateError('The key store is busy.');
    }
    if (absences > 0) {
      absences--;
      return null;
    }
    return key;
  }

  @override
  Future<void> write(DatabaseKey key) async {}

  @override
  Future<void> delete() async {}

  @override
  DatabaseKeyStore named(KeyName name) => this;
}

void main() {
  late MemoryKeyStore keys;
  late MemoryKeyStore valueKeys;

  setUp(() {
    keys = MemoryKeyStore();
    valueKeys = keys.named(ValueVault.keyName);
  });

  test(
    'the first cipher keeps a new key apart from the key of the database',
    () async {
      // Arrange
      final vault = ValueVault(valueKeys);

      // Act
      await vault.cipher();

      // Assert
      expect(valueKeys.key, isNotNull);
      expect(keys.key, isNull);
    },
  );

  test('the key is read once and the same cipher is given after', () async {
    // Arrange
    final vault = ValueVault(valueKeys);
    final first = await vault.cipher();
    valueKeys.refuses = true;

    // Act
    final second = await vault.cipher();

    // Assert
    expect(second, same(first));
  });

  test('a key store that refuses the key makes the cipher throw', () async {
    // Arrange
    valueKeys.refuses = true;
    final vault = ValueVault(valueKeys);

    // Act
    final cipher = vault.cipher();

    // Assert
    await expectLater(cipher, throwsStateError);
  });

  test('rows without encrypted values never read the key store', () async {
    // Arrange
    valueKeys.refuses = true;
    final vault = ValueVault(valueKeys);
    const rows = {'theme': '"dark"'};

    // Act
    final opened = await vault.open(rows);

    // Assert
    expect(opened.json, rows);
    expect(opened.issues, isEmpty);
  });

  test('the encrypted rows are decrypted with the key kept', () async {
    // Arrange
    final key = DatabaseKey.generate();
    valueKeys.key = key;
    final stored = ValueCipher(key)
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(valueKeys)
        .open({'pin': stored, 'theme': '"dark"'});

    // Assert
    expect(opened.json, {'pin': '"1234"', 'theme': '"dark"'});
    expect(opened.encrypted, {'pin'});
    expect(opened.unread, isEmpty);
    expect(opened.issues, isEmpty);
  });

  test('a lost key keeps the encrypted rows aside and makes no key', () async {
    // Arrange
    final stored = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(
      valueKeys,
      delays: _noWait,
    ).open({'pin': stored, 'theme': '"dark"'});

    // Assert
    expect(opened.json, {'theme': '"dark"'});
    expect(opened.unread, {'pin'});
    expect(opened.issues.single, isA<PreferenceValueKeyLost>());
    expect((opened.issues.single as PreferenceValueKeyLost).keys, {'pin'});
    expect(valueKeys.key, isNull);
  });

  test('a key store that throws for a moment is read again', () async {
    // Arrange
    final key = DatabaseKey.generate();
    final flaky = _FlakyKeyStore(key: key, failures: 2);
    final stored = ValueCipher(key)
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(
      flaky,
      delays: _noWait,
    ).open({'pin': stored});

    // Assert
    expect(opened.json, {'pin': '"1234"'});
    expect(opened.issues, isEmpty);
    expect(flaky.reads, 3);
  });

  test('a key store without the key for a moment is read again', () async {
    // Arrange
    final key = DatabaseKey.generate();
    final flaky = _FlakyKeyStore(key: key, absences: 1);
    final stored = ValueCipher(key)
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(
      flaky,
      delays: _noWait,
    ).open({'pin': stored});

    // Assert
    expect(opened.json, {'pin': '"1234"'});
    expect(opened.issues, isEmpty);
    expect(flaky.reads, 2);
  });

  test('a key store is read three times before an issue', () async {
    // Arrange
    final flaky = _FlakyKeyStore(key: DatabaseKey.generate(), failures: 9);
    final stored = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(
      flaky,
      delays: _noWait,
    ).open({'pin': stored});

    // Assert
    expect(flaky.reads, 3);
    expect(opened.unread, {'pin'});
    expect(opened.issues.single, isA<PreferenceValueKeyUnavailable>());
  });

  test('the reads of the key are spaced by the delays given', () async {
    // Arrange
    final flaky = _FlakyKeyStore(key: DatabaseKey.generate(), failures: 9);
    final stored = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');
    final watch = Stopwatch()..start();

    // Act
    await ValueVault(
      flaky,
      delays: const [Duration(milliseconds: 20), Duration(milliseconds: 40)],
    ).open({'pin': stored});

    // Assert
    expect(
      watch.elapsed,
      greaterThanOrEqualTo(const Duration(milliseconds: 60)),
    );
    expect(ValueVault.retryDelays, hasLength(2));
  });

  test('a key store that refuses the key keeps the encrypted rows', () async {
    // Arrange
    valueKeys.refuses = true;
    final stored = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(
      valueKeys,
      delays: _noWait,
    ).open({'pin': stored});

    // Assert
    expect(opened.json, isEmpty);
    expect(opened.unread, {'pin'});
    expect(opened.issues.single, isA<PreferenceValueKeyUnavailable>());
  });

  test('a row written with another key is kept aside alone', () async {
    // Arrange
    final key = DatabaseKey.generate();
    valueKeys.key = key;
    final good = ValueCipher(key)
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');
    final foreign = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('token'), json: '"abc"');

    // Act
    final opened = await ValueVault(valueKeys)
        .open({'pin': good, 'token': foreign});

    // Assert
    expect(opened.json, {'pin': '"1234"'});
    expect(opened.unread, {'token'});
    expect(opened.issues.single, isA<PreferenceValueRejected>());
    expect(valueKeys.key, key);
  });

  test('a vault of the web encrypts nothing and reads no key', () async {
    // Arrange
    final vault = ValueVault(null);
    final stored = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final cipher = await vault.cipher();
    final opened = await vault.open({'pin': stored});

    // Assert
    expect(vault.encrypts, isFalse);
    expect(cipher, isNull);
    expect(opened.json, {'pin': stored});
    expect(opened.issues, isEmpty);
  });

  test('an issue names the keys and never a value', () async {
    // Arrange
    final stored = ValueCipher(DatabaseKey.generate())
        .encrypt(key: const PreferenceKey('pin'), json: '"1234"');

    // Act
    final opened = await ValueVault(
      valueKeys,
      delays: _noWait,
    ).open({'pin': stored});

    // Assert
    expect(opened.issues.single.toString(), contains('pin'));
    expect(opened.issues.single.toString(), isNot(contains('1234')));
  });
}
