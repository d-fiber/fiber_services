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
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/web_safe_int.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

/// The largest `int` a browser keeps exactly, 2^53 - 1.
const int _maxSafe = 9007199254740991;

/// A module without tables, whose lease keeps the database open across a
/// release of the preferences.
final class _KeepOpenModule extends DatabaseModule {
  const _KeepOpenModule();

  @override
  ModuleName get name => ModuleName('keep_open');

  @override
  List<DatabaseMigration> get migrations => const [];
}

void main() {
  late MemoryPreferencesStorage storage;
  late MemoryKeyStore keys;

  Future<void> start() => Preferences.initialize(storage: storage, keys: keys);

  Future<void> restart() async {
    await Preferences.dispose();
    await start();
  }

  setUp(() {
    storage = MemoryPreferencesStorage();
    keys = MemoryKeyStore();
  });
  tearDown(() async {
    debugIntsAreWeb = null;
    await Preferences.dispose();
  });

  group('-0.0', () {
    test('a plain and an encrypted -0.0 survive a restart exactly', () async {
      // Arrange
      await start();
      final plain = PreferenceDouble(key: 'plain');
      final secret = PreferenceDoubleOrNull(key: 'secret', encrypted: true);

      // Act
      await plain.set(-0.0); // ignore: prefer_int_literals
      await secret.set(-0.0); // ignore: prefer_int_literals
      await restart();

      // Assert
      expect(plain.value, 0);
      expect(plain.value.isNegative, isTrue);
      expect(secret.value!.isNegative, isTrue);
      expect(storage.values['plain'], '-0.0');
    });

    test('0.0 set after -0.0 is written back as 0.0', () async {
      // Arrange
      await start();
      final ratio = PreferenceDouble(key: 'ratio', defaultValue: 1);
      await ratio.set(-0.0); // ignore: prefer_int_literals

      // Act
      await ratio.set(0);
      await restart();

      // Assert
      expect(ratio.value.isNegative, isFalse);
      expect(storage.values['ratio'], '0.0');
    });

    test('-0.0 set on a default of 0.0 is kept, not taken for it', () async {
      // Arrange
      await start();
      final ratio = PreferenceDouble(key: 'ratio');

      // Act
      await ratio.set(-0.0); // ignore: prefer_int_literals

      // Assert
      expect(ratio.isStored, isTrue);
      expect(ratio.value.isNegative, isTrue);
    });
  });

  group('ints on a phone or a desktop', () {
    test('every int of 64 bits survives a restart, encrypted too', () async {
      // Arrange
      await start();
      const values = [
        9223372036854775807,
        -9223372036854775808,
        _maxSafe + 2,
        -_maxSafe - 2,
      ];
      final preferences = [
        for (var index = 0; index < values.length; index++)
          PreferenceInt(key: 'int $index', encrypted: index.isOdd),
      ];

      // Act
      for (var index = 0; index < values.length; index++) {
        await preferences[index].set(values[index]);
      }
      await restart();

      // Assert
      expect([for (final preference in preferences) preference.value], values);
    });

    test('an int of 64 bits survives the SQLite database exactly', () async {
      // Arrange
      final database = sqlite3.openInMemory();
      final lease = await Database.open(
        module: const _KeepOpenModule(),
        database: database,
        keys: MemoryKeyStore(),
      );
      addTearDown(lease.release);
      await Preferences.initialize(database: database, keys: keys);
      final id = PreferenceIntOrNull(key: 'id');

      // Act
      await id.set(9223372036854775807);
      await Preferences.dispose();
      await Preferences.initialize(database: database, keys: keys);

      // Assert
      expect(id.value, 9223372036854775807);
    });
  });

  group('ints on the web', () {
    test(
      'an int beyond 2^53 - 1 makes set throw, and writes nothing',
      () async {
        // Arrange
        debugIntsAreWeb = true;
        await start();
        final count = PreferenceInt(key: 'count');

        // Act
        final set = count.set(_maxSafe + 1);

        // Assert
        await expectLater(
          set,
          throwsA(
            isA<PreferenceIntPrecisionError>()
                .having((error) => error.key, 'key', 'count')
                .having(
                  (error) => error.message,
                  'message',
                  contains('String'),
                ),
          ),
        );
        expect(count.value, 0);
        expect(storage.values, isEmpty);
      },
    );

    test('the largest and the smallest safe ints are kept', () async {
      // Arrange
      debugIntsAreWeb = true;
      await start();
      final largest = PreferenceInt(key: 'largest');
      final smallest = PreferenceIntOrNull(key: 'smallest');

      // Act
      final savedLargest = await largest.set(_maxSafe);
      final savedSmallest = await smallest.set(-_maxSafe);

      // Assert
      expect(savedLargest, isTrue);
      expect(savedSmallest, isTrue);
      expect(largest.value, _maxSafe);
      expect(smallest.value, -_maxSafe);
    });

    test('an update past 2^53 - 1 throws and keeps the value', () async {
      // Arrange
      debugIntsAreWeb = true;
      await start();
      final count = PreferenceIntOrNull(key: 'count');
      await count.set(_maxSafe);

      // Act
      final update = count.update((value) => -(value! + 1));

      // Assert
      await expectLater(update, throwsA(isA<PreferenceIntPrecisionError>()));
      expect(count.value, _maxSafe);
      expect(await count.set(1), isTrue);
    });

    test('the error of an encrypted preference never shows the value', () {
      // Arrange
      final error = PreferenceIntPrecisionError(
        key: const PreferenceKey('pin'),
        value: _maxSafe + 2,
        isEncrypted: true,
      );

      // Act
      final text = error.toString();

      // Assert
      expect(text, startsWith('PreferenceIntPrecisionError: '));
      expect(text, contains('"pin"'));
      expect(text, isNot(contains('${_maxSafe + 2}')));
    });

    test('a bound beyond 2^53 - 1 does not hide the error', () async {
      // Arrange
      debugIntsAreWeb = true;
      await start();
      final count = PreferenceInt(key: 'count', max: _maxSafe + 10);

      // Act
      final set = count.set(_maxSafe + 20);

      // Assert
      await expectLater(set, throwsA(isA<PreferenceIntPrecisionError>()));
    });
  });
}
