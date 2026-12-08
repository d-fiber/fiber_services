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
import 'package:fiber_services/database.preferences.tables.g.dart';
import 'package:fiber_services/src/core/preferences/storage/database_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../../support/preferences/legacy_preferences_module.dart';

Future<DatabasePreferencesStorage> _openStorage([
  CommonDatabase? database,
]) async {
  final storage = await DatabasePreferencesStorage.open(
    database: database ?? sqlite3.openInMemory(),
    keys: MemoryKeyStore(),
  );
  addTearDown(storage.close);
  return storage;
}

List<String> _columnsOf(CommonDatabase database) => [
  for (final row in database.select(
    'SELECT name, type, "notnull", pk '
    "FROM pragma_table_info('preferences_values') ORDER BY cid",
  ))
    '${row['name']} ${row['type']} ${row['notnull']} ${row['pk']}',
];

void main() {
  group('DatabasePreferencesStorage', () {
    test('reads back what it kept and forgets a deleted key', () async {
      // Arrange
      final storage = await _openStorage();
      await storage.write(key: 'theme', json: '"dark"');

      // Act
      await storage.write(key: 'launch_count', json: '2');
      await storage.delete('theme');

      // Assert
      expect(await storage.readAll(), {'launch_count': '2'});
    });

    test('a second write of a key replaces the first', () async {
      // Arrange
      final storage = await _openStorage();
      await storage.write(key: 'launch_count', json: '1');

      // Act
      await storage.write(key: 'launch_count', json: '2');

      // Assert
      expect(await storage.readAll(), {'launch_count': '2'});
    });

    test('a delete of a key never kept changes nothing', () async {
      // Arrange
      final storage = await _openStorage();
      await storage.write(key: 'a', json: '1');

      // Act
      await storage.delete('b');

      // Assert
      expect(await storage.readAll(), {'a': '1'});
    });

    test('clear forgets every key', () async {
      // Arrange
      final storage = await _openStorage();
      await storage.write(key: 'a', json: '1');
      await storage.write(key: 'b', json: '2');

      // Act
      await storage.clear();

      // Assert
      expect(await storage.readAll(), isEmpty);
    });

    test('close gives back its lease of the database', () async {
      // Arrange
      final storage = await DatabasePreferencesStorage.open(
        database: sqlite3.openInMemory(),
        keys: MemoryKeyStore(),
      );

      // Act
      await storage.close();

      // Assert
      expect(Database.leaseCount, 0);
    });
  });

  group('the schema of before', () {
    test(
      'the generated table has the columns of the hand-written one',
      () async {
        // Arrange
        final legacy = sqlite3.openInMemory()
          ..execute(LegacyPreferencesModule.createValues);
        addTearDown(legacy.close);

        // Act
        final tables = await PreferencesTables.inMemory();
        addTearDown(tables.close);

        // Assert
        expect(_columnsOf(tables.database), _columnsOf(legacy));
      },
    );

    test('the generated module has the name and the version of the '
        'hand-written one', () {
      // Arrange
      const legacy = LegacyPreferencesModule();

      // Act
      const module = PreferencesTables.module;

      // Assert
      expect('${module.name}', '${legacy.name}');
      expect(module.version, legacy.version);
    });

    test(
      'a database made by the hand-written module keeps its values',
      () async {
        // Arrange
        final database = sqlite3.openInMemory();
        final lease = await Database.open(
          module: const LegacyPreferencesModule(),
          database: database,
          keys: MemoryKeyStore(),
        );
        addTearDown(lease.release);
        lease.database.execute(
          'INSERT INTO preferences_values (key, value) VALUES (?, ?)',
          ['launch_count', '3'],
        );

        // Act
        final storage = await _openStorage(database);

        // Assert
        expect(await storage.readAll(), {'launch_count': '3'});
        expect(Database.versionOf(PreferencesTables.module.name), 1);
      },
    );
  });
}
