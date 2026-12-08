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
import 'package:fiber_services/src/core/preferences/database/preferences_dao.dart';
import 'package:fiber_services/src/core/preferences/database/stored_preference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

Future<PreferencesDao> _openDao([CommonDatabase? database]) async {
  final dao = await PreferencesDao.open(
    database: database ?? sqlite3.openInMemory(),
    keys: MemoryKeyStore(),
  );
  addTearDown(dao.close);
  return dao;
}

void main() {
  group('PreferencesDao', () {
    test('getAll gives every row in the order of their keys', () async {
      // Arrange
      final dao = await _openDao();
      dao.save(const StoredPreference(key: 'theme', value: '"dark"'));

      // Act
      dao.save(const StoredPreference(key: 'launch_count', value: '2'));

      // Assert
      expect(
        [for (final row in dao.getAll()) '${row.key}=${row.value}'],
        ['launch_count=2', 'theme="dark"'],
      );
    });

    test('get gives the row of a key, and null for a key never kept', () async {
      // Arrange
      final dao = await _openDao();

      // Act
      dao.save(const StoredPreference(key: 'theme', value: '"dark"'));

      // Assert
      expect(dao.get('theme')?.value, '"dark"');
      expect(dao.get('locale'), isNull);
    });

    test('save over a kept key replaces its value', () async {
      // Arrange
      final dao = await _openDao();
      dao.save(const StoredPreference(key: 'launch_count', value: '1'));

      // Act
      dao.save(const StoredPreference(key: 'launch_count', value: '2'));

      // Assert
      expect(dao.getAll(), hasLength(1));
      expect(dao.get('launch_count')?.value, '2');
    });

    test('delete forgets one key and leaves the others', () async {
      // Arrange
      final dao = await _openDao();
      dao
        ..save(const StoredPreference(key: 'a', value: '1'))
        ..save(const StoredPreference(key: 'b', value: '2'));

      // Act
      dao.delete('a');

      // Assert
      expect([for (final row in dao.getAll()) row.key], ['b']);
    });

    test('delete of a key never kept changes nothing', () async {
      // Arrange
      final dao = await _openDao();
      dao.save(const StoredPreference(key: 'a', value: '1'));

      // Act
      dao.delete('b');

      // Assert
      expect([for (final row in dao.getAll()) row.key], ['a']);
    });

    test('deleteAll empties the table', () async {
      // Arrange
      final dao = await _openDao();
      dao
        ..save(const StoredPreference(key: 'a', value: '1'))
        ..save(const StoredPreference(key: 'b', value: '2'));

      // Act
      dao.deleteAll();

      // Assert
      expect(dao.getAll(), isEmpty);
    });

    test('watchAll gives the rows now, then after a write', () async {
      // Arrange
      final dao = await _openDao();
      dao.save(const StoredPreference(key: 'a', value: '1'));
      final seen = <List<String>>[];
      final subscription = dao.watchAll().listen(
        (rows) => seen.add([for (final row in rows) row.value]),
      );
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      dao.save(const StoredPreference(key: 'a', value: '2'));
      await pumpEventQueue();

      // Assert
      expect(seen, [
        ['1'],
        ['2'],
      ]);
    });

    test('keeps its rows in the table preferences_values', () async {
      // Arrange
      final database = sqlite3.openInMemory();
      final dao = await _openDao(database);

      // Act
      dao.save(const StoredPreference(key: 'theme', value: '"dark"'));

      // Assert
      expect(database.select('SELECT key, value FROM preferences_values'), [
        {'key': 'theme', 'value': '"dark"'},
      ]);
    });

    test('close gives back its lease of the database', () async {
      // Arrange
      final dao = await PreferencesDao.open(
        database: sqlite3.openInMemory(),
        keys: MemoryKeyStore(),
      );

      // Act
      dao.close();

      // Assert
      expect(Database.leaseCount, 0);
    });
  });
}
