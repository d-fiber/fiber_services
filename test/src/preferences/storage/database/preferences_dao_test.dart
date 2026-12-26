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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/src/preferences/storage/database/preferences_dao.dart';
import 'package:fiber_services/src/preferences/storage/database/stored_preference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

Future<PreferencesDao> _initializeDao([CommonDatabase? database]) async {
  final dao = PreferencesDao();
  await dao.initialize(database: database ?? sqlite3.openInMemory(), keys: MemoryKeyStore());
  addTearDown(dao.dispose);
  return dao;
}

void main() {
  group('PreferencesDao', () {
    test('all.get gives every row in the order of their keys', () async {
      // Arrange
      final dao = await _initializeDao();
      dao.save(const StoredPreference(key: 'theme', value: '"dark"'));

      // Act
      dao.save(const StoredPreference(key: 'launch_count', value: '2'));

      // Assert
      expect(dao.all.get().map((row) => '${row.key}=${row.value}').toList(), ['launch_count=2', 'theme="dark"']);
    });

    test('key.get gives the row of a key, and null for a key never kept', () async {
      // Arrange
      final dao = await _initializeDao();

      // Act
      dao.save(const StoredPreference(key: 'theme', value: '"dark"'));

      // Assert
      expect(dao.key('theme').get()?.value, '"dark"');
      expect(dao.key('locale').get(), isNull);
    });

    test('save over a kept key replaces its value', () async {
      // Arrange
      final dao = await _initializeDao();
      dao.save(const StoredPreference(key: 'launch_count', value: '1'));

      // Act
      dao.save(const StoredPreference(key: 'launch_count', value: '2'));

      // Assert
      expect(dao.all.get(), hasLength(1));
      expect(dao.key('launch_count').get()?.value, '2');
    });

    test('key.delete forgets one key and leaves the others', () async {
      // Arrange
      final dao = await _initializeDao();
      dao
        ..save(const StoredPreference(key: 'a', value: '1'))
        ..save(const StoredPreference(key: 'b', value: '2'));

      // Act
      dao.key('a').delete();

      // Assert
      expect(dao.all.get().map((row) => row.key).toList(), ['b']);
    });

    test('key.delete of a key never kept changes nothing', () async {
      // Arrange
      final dao = await _initializeDao();
      dao.save(const StoredPreference(key: 'a', value: '1'));

      // Act
      dao.key('b').delete();

      // Assert
      expect(dao.all.get().map((row) => row.key).toList(), ['a']);
    });

    test('all.delete empties the table', () async {
      // Arrange
      final dao = await _initializeDao();
      dao
        ..save(const StoredPreference(key: 'a', value: '1'))
        ..save(const StoredPreference(key: 'b', value: '2'));

      // Act
      dao.all.delete();

      // Assert
      expect(dao.all.get(), isEmpty);
    });

    test('all.stream gives the rows now, then after a write', () async {
      // Arrange
      final dao = await _initializeDao();
      dao.save(const StoredPreference(key: 'a', value: '1'));
      final seen = <List<String>>[];
      final subscription = dao.all.stream().listen((rows) => seen.add(rows.map((row) => row.value).toList()));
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
      final dao = await _initializeDao(database);

      // Act
      dao.save(const StoredPreference(key: 'theme', value: '"dark"'));

      // Assert
      expect(database.select('SELECT key, value FROM preferences_values'), [
        {'key': 'theme', 'value': '"dark"'},
      ]);
    });

    test('dispose gives back its lease of the database', () async {
      // Arrange
      final dao = PreferencesDao();
      await dao.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());

      // Act
      await dao.dispose();

      // Assert
      expect(Database.leaseCount, 0);
    });
  });
}
