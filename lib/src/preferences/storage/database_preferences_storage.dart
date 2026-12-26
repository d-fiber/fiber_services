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
import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/preferences/storage/database/preferences_dao.dart';
import 'package:fiber_services/src/preferences/storage/database/stored_preference.dart';
import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_at_key.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_selection.dart';
import 'package:sqlite3/common.dart';

/// The [PreferencesStorage] of the app: the table `preferences_values` of
/// the encrypted database of the app, read and written through a
/// [PreferencesDao].
///
/// `Preferences.initialize()` sets it up when a test gives no storage of its
/// own, so an app never builds one. A test of what reaches the database
/// sets it up on a database in memory:
///
/// ```dart
/// final storage = DatabasePreferencesStorage();
/// await storage.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
/// await storage.key('launch_count').save('2');
/// await storage.all.get(); // {launch_count: 2}
/// await storage.dispose();
/// ```
final class DatabasePreferencesStorage with Initializable implements PreferencesStorage {
  final PreferencesDao _dao;

  /// The storage that reads and writes the rows of [dao], a new
  /// [PreferencesDao] when none is given, and disposes it on [dispose].
  DatabasePreferencesStorage({PreferencesDao? dao}) : _dao = dao ?? PreferencesDao();

  /// Sets the storage up in the database of the app, setting the database
  /// up first when no other package did.
  ///
  /// [database] and [keys] replace the database file and the key store, for
  /// a test. It throws the `DatabaseSetupError`s of the database as they
  /// are.
  Future<void> initialize({CommonDatabase? database, DatabaseKeyStore keys = const DatabaseKeyStore.secure()}) =>
      initializing(() => _dao.initialize(database: database, keys: keys));

  @override
  StoredJsonSelection get all => _DatabaseJsonSelection(_dao);

  @override
  StoredJsonAtKey key(String key) => _DatabaseJsonAtKey(dao: _dao, key: key);

  @override
  Future<void> dispose() => disposing(_dao.dispose);
}

/// Every row of a [DatabasePreferencesStorage].
final class _DatabaseJsonSelection implements StoredJsonSelection {
  final PreferencesDao _dao;

  const _DatabaseJsonSelection(this._dao);

  @override
  Future<Map<String, String>> get() async => {for (final row in _dao.all.get()) row.key: row.value};

  @override
  Future<void> delete() async => _dao.all.delete();
}

/// The row of one key of a [DatabasePreferencesStorage].
final class _DatabaseJsonAtKey implements StoredJsonAtKey {
  final PreferencesDao _dao;
  final String _key;

  const _DatabaseJsonAtKey({required PreferencesDao dao, required String key}) : _dao = dao, _key = key;

  @override
  Future<String?> get() async => _dao.key(_key).get()?.value;

  @override
  Future<void> save(String json) async => _dao.save(StoredPreference(key: _key, value: json));

  @override
  Future<void> delete() async => _dao.key(_key).delete();
}
