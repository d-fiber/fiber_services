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
import 'package:fiber_services/gen/database/preferences.tables.g.dart';
import 'package:fiber_services/src/preferences/storage/database_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../../support/preferences/legacy_preferences_module.dart';

Future<DatabasePreferencesStorage> _initializeStorage([CommonDatabase? database]) async {
  final storage = DatabasePreferencesStorage();
  await storage.initialize(database: database ?? sqlite3.openInMemory(), keys: MemoryKeyStore());
  addTearDown(storage.dispose);
  return storage;
}

List<String> _columnsOf(CommonDatabase database) => database
    .select(
      'SELECT name, type, "notnull", pk '
      "FROM pragma_table_info('preferences_values') ORDER BY cid",
    )
    .map((row) => '${row['name']} ${row['type']} ${row['notnull']} ${row['pk']}')
    .toList();

void main() {
  group('DatabasePreferencesStorage', () {
    test('reads back what it kept and forgets a deleted key', () async {
      // Arrange
      final storage = await _initializeStorage();
      await storage.key('theme').save('"dark"');

      // Act
      await storage.key('launch_count').save('2');
      await storage.key('theme').delete();

      // Assert
      expect(await storage.all.get(), {'launch_count': '2'});
    });

    test('a second write of a key replaces the first', () async {
      // Arrange
      final storage = await _initializeStorage();
      await storage.key('launch_count').save('1');

      // Act
      await storage.key('launch_count').save('2');

      // Assert
      expect(await storage.all.get(), {'launch_count': '2'});
    });

    test('a delete of a key never kept changes nothing', () async {
      // Arrange
      final storage = await _initializeStorage();
      await storage.key('a').save('1');

      // Act
      await storage.key('b').delete();

      // Assert
      expect(await storage.all.get(), {'a': '1'});
    });

    test('all.delete forgets every key', () async {
      // Arrange
      final storage = await _initializeStorage();
      await storage.key('a').save('1');
      await storage.key('b').save('2');

      // Act
      await storage.all.delete();

      // Assert
      expect(await storage.all.get(), isEmpty);
    });

    test('dispose gives back its lease of the database', () async {
      // Arrange
      final storage = DatabasePreferencesStorage();
      await storage.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());

      // Act
      await storage.dispose();

      // Assert
      expect(Database.leaseCount, 0);
    });
  });

  group('the schema of before', () {
    test('the generated table has the columns of the hand-written one', () async {
      // Arrange
      final legacy = sqlite3.openInMemory()..execute(LegacyPreferencesModule.createValues);
      addTearDown(legacy.close);

      // Act
      final tables = PreferencesTables();
      await tables.initialize(isInMemory: true);
      addTearDown(tables.dispose);

      // Assert
      expect(_columnsOf(tables.database), _columnsOf(legacy));
    });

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

    test('a database made by the hand-written module keeps its values', () async {
      // Arrange
      final database = sqlite3.openInMemory();
      final lease = await Database.open(
        module: const LegacyPreferencesModule(),
        database: database,
        keys: MemoryKeyStore(),
      );
      addTearDown(lease.release);
      lease.database.execute('INSERT INTO preferences_values (key, value) VALUES (?, ?)', ['launch_count', '3']);

      // Act
      final storage = await _initializeStorage(database);

      // Assert
      expect(await storage.all.get(), {'launch_count': '3'});
      expect(Database.versionOf(PreferencesTables.module.name), 1);
    });
  });
}
