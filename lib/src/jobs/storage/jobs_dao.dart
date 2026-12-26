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
import 'package:fiber_services/gen/database/jobs.tables.g.dart';
import 'package:fiber_services/src/jobs/storage/dao/attempt_writes.dart';
import 'package:fiber_services/src/jobs/storage/dao/job_reads.dart';
import 'package:fiber_services/src/jobs/storage/dao/job_writes.dart';
import 'package:fiber_services/src/jobs/storage/dao/lease_writes.dart';
import 'package:sqlite3/common.dart';

/// Every read and write of the tables of the jobs: `jobs_jobs`, the jobs
/// themselves, `jobs_attempts`, their attempts, and `jobs_dependencies`,
/// which job waits for which.
///
/// The queue decides what happens to a job; this class only says how it is
/// written, so that the SQL, the indexes the pick relies on and the shape
/// of the rows live in one place. It never decides on its own: a job is
/// started, ended or queued again because the caller says so.
///
/// ```dart
/// final dao = await JobsDao.open(
///   database: sqlite3.openInMemory(),
///   keys: MemoryKeyStore(),
/// );
/// final id = dao.writes.insert(draft: draft, after: const []);
/// dao.reads.ready(now: DateTime.utc(2026, 5, 4), unmetMask: 0, limit: 4); // [id]
/// dao.close();
/// ```
///
/// Every method is synchronous, as the database is. A write the tables
/// refuse throws a `DatabaseWriteRejectedError`, and a method called after
/// [close] throws a `DatabaseLeaseReleasedError`.
final class JobsDao {
  final JobsTables _tables;

  /// The reads of the jobs, their attempts and their dependencies.
  final JobReads reads;

  /// The writes of the jobs and their dependencies.
  final JobWrites writes;

  /// The writes of the attempts.
  final AttemptWrites attempts;

  /// The leases of the running jobs.
  final LeaseWrites leases;

  JobsDao._(this._tables)
    : reads = JobReads(_tables),
      writes = JobWrites(_tables),
      attempts = AttemptWrites(_tables),
      leases = LeaseWrites(_tables);

  /// Opens the tables of the jobs in the database of the app, opening the
  /// database first when no other package did, and brings them up to date.
  ///
  /// [database] and [keys] replace the database file and the key store of
  /// the system, for a test. It throws the `DatabaseSetupError`s of the
  /// database as they are.
  static Future<JobsDao> open({
    CommonDatabase? database,
    DatabaseKeyStore keys = const DatabaseKeyStore.secure(),
  }) async => JobsDao._(await JobsTables.open(database: database, keys: keys));

  /// Runs [action] so that its reads and writes see the same jobs, and its
  /// writes are kept all together, or none of them when it throws.
  ///
  /// A check followed by a write, such as the key of a job looked up before
  /// a job is inserted under it, goes in one transaction, so that no other
  /// write slips between the two. [action] is synchronous.
  R transaction<R>(R Function() action) => _tables.transaction(action);

  /// A number that changes each time another connection, such as another
  /// engine on the same file, commits a write.
  int dataVersion() => _tables.database.select('PRAGMA data_version').single.values.single! as int;

  /// Releases the lease of the database this DAO holds. The database itself
  /// closes with the last lease of the app. Calling it twice does nothing.
  void close() => _tables.close();
}
