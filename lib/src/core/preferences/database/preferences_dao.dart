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
import 'package:fiber_services/src/core/preferences/database/stored_preference.dart';
import 'package:sqlite3/common.dart';

/// Every read and write of the table `preferences_values`, whose rows keep
/// one JSON text under each key of a preference.
///
/// The preferences never write SQL and never reach the generated tables:
/// they go through this class, so the shape of the table lives in one
/// place. A test that checks what the database keeps opens one on a
/// database in memory and reads the rows back:
///
/// ```dart
/// final dao = await PreferencesDao.open(
///   database: sqlite3.openInMemory(),
///   keys: MemoryKeyStore(),
/// );
/// dao.save(const StoredPreference(key: 'theme', value: '"dark"'));
/// dao.get('theme')?.value; // "dark"
/// dao.close();
/// ```
///
/// Every method is synchronous, as the database is: a read returns its rows
/// at once. A method called after [close] throws a
/// `DatabaseLeaseReleasedError`.
final class PreferencesDao {
  final PreferencesTables _tables;

  PreferencesDao._(this._tables);

  /// Opens the table in the database of the app, opening the database first
  /// when no other package did, and brings the table up to date.
  ///
  /// [database] and [keys] replace the database file and the key store of
  /// the system, for a test. It throws the `DatabaseSetupError`s of the
  /// database as they are.
  static Future<PreferencesDao> open({
    CommonDatabase? database,
    DatabaseKeyStore keys = const DatabaseKeyStore.secure(),
  }) async => PreferencesDao._(
    await PreferencesTables.open(database: database, keys: keys),
  );

  /// Every row of the table, in the order of their keys.
  List<StoredPreference> getAll() =>
      _tables.values.order(column: (row) => row.key).get();

  /// The row kept under [key], or `null` when there is none.
  StoredPreference? get(String key) => _tables.values.find(key);

  /// The rows of the table now, then again after each write that changes
  /// them, in the order of their keys.
  ///
  /// A write that leaves the rows as they were, such as a value written
  /// again, gives nothing. The stream ends on [close].
  Stream<List<StoredPreference>> watchAll() =>
      _tables.values.order(column: (row) => row.key).stream();

  /// Keeps [preference] in place of the row under its key, or as a new row
  /// when there is none.
  ///
  /// Throws a `DatabaseWriteRejectedError` when the table refuses it.
  void save(StoredPreference preference) =>
      _tables.values.upsert(preference).orThrow();

  /// Deletes the row kept under [key]; nothing happens when there is none.
  void delete(String key) => _tables.values.deleteEach([key]).orThrow();

  /// Deletes every row of the table.
  void deleteAll() => _tables.values.all.entireTable().delete().orThrow();

  /// Releases the lease of the database this DAO holds. The database itself
  /// closes with the last lease of the app.
  void close() => _tables.close();
}
