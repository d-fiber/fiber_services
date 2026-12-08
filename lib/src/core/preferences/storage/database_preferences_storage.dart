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
import 'package:fiber_services/src/core/preferences/storage/preferences_storage.dart';
import 'package:sqlite3/common.dart';

/// The [PreferencesStorage] of the app: the table `preferences_values` of
/// the encrypted database of the app, read and written through a
/// [PreferencesDao].
///
/// `Preferences.initialize()` opens it when a test gives no storage of its
/// own, so an app never builds one. A test of what reaches the database
/// opens it on a database in memory:
///
/// ```dart
/// final storage = await DatabasePreferencesStorage.open(
///   database: sqlite3.openInMemory(),
///   keys: MemoryKeyStore(),
/// );
/// await storage.write(key: 'launch_count', json: '2');
/// await storage.readAll(); // {launch_count: 2}
/// await storage.close();
/// ```
final class DatabasePreferencesStorage implements PreferencesStorage {
  final PreferencesDao _dao;

  /// The storage that reads and writes the rows of the given DAO, and
  /// closes it on [close].
  DatabasePreferencesStorage(this._dao);

  /// The storage in the database of the app, opened first when no other
  /// package did.
  ///
  /// [database] and [keys] replace the database file and the key store, for
  /// a test. It throws the `DatabaseSetupError`s of the database as they
  /// are.
  static Future<DatabasePreferencesStorage> open({
    required CommonDatabase? database,
    required DatabaseKeyStore keys,
  }) async => DatabasePreferencesStorage(
    await PreferencesDao.open(database: database, keys: keys),
  );

  @override
  Future<Map<String, String>> readAll() async => {
    for (final row in _dao.getAll()) row.key: row.value,
  };

  @override
  Future<void> write({required String key, required String json}) async =>
      _dao.save(StoredPreference(key: key, value: json));

  @override
  Future<void> delete(String key) async => _dao.delete(key);

  @override
  Future<void> clear() async => _dao.deleteAll();

  @override
  Future<void> close() async => _dao.close();
}
