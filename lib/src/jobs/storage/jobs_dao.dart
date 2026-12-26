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

import 'dart:convert';

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/gen/database/jobs.tables.g.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/scheduling/job_wake.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_error_updates.dart';
import 'package:fiber_services/src/jobs/storage/schema/attempt_id.dart';
import 'package:fiber_services/src/jobs/storage/schema/attempt_row.dart';
import 'package:fiber_services/src/jobs/storage/schema/dependency_row.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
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
/// final id = dao.insert(draft: draft, after: const []);
/// dao.ready(now: DateTime.utc(2026, 5, 4), unmetMask: 0, limit: 4); // [id]
/// dao.close();
/// ```
///
/// Every method is synchronous, as the database is. A write the tables
/// refuse throws a `DatabaseWriteRejectedError`, and a method called after
/// [close] throws a `DatabaseLeaseReleasedError`.
final class JobsDao {
  final JobsTables _tables;

  JobsDao._(this._tables);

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

  /// The job [id], `null` when there is none.
  JobRow? find(JobId id) => _tables.jobs.find(id);

  /// The job queued or running that holds [key], `null` when none does.
  ///
  /// The column `active_key` is unique, so there is one such job at most.
  JobRow? activeWithKey(JobKey key) => _tables.jobs.where((o) => o.activeKey.eq(key)).first();

  /// The job inserted last with [key], ended or not, `null` when none was.
  JobRow? latestWithKey(JobKey key) =>
      _tables.jobs.where((o) => o.key.eq(key)).order(column: (o) => o.id, isDescending: true).first();

  /// The jobs in [state]: the queued ones in the order [ready] picks them,
  /// the running ones in the order they were inserted, the ended ones the
  /// latest ended first.
  List<JobRow> inState(JobState state) {
    final jobs = _tables.jobs.where((o) => o.state.eq(state));
    return switch (state) {
      JobState.queued =>
        jobs.order(column: (o) => o.priority).order(column: (o) => o.nextRunAt).order(column: (o) => o.id).get(),
      JobState.running => jobs.order(column: (o) => o.id).get(),
      JobState.done || JobState.failed || JobState.cancelled =>
        jobs
            .order(column: (o) => o.finishedAt, isDescending: true)
            .order(column: (o) => o.id, isDescending: true)
            .get(),
    };
  }

  /// How many jobs are in [state], counted on the index without reading
  /// the rows.
  int countInState(JobState state) => _tables.jobs.where((o) => o.state.eq(state)).count();

  /// The attempts of the job [id], the first one first.
  List<AttemptRow> attemptsOf(JobId id) =>
      _tables.attempts.where((o) => o.job.eq(id)).order(column: (o) => o.number).get();

  /// Up to [limit] queued jobs due at [now], none of whose requirements is
  /// in [unmetMask], whose dependencies are all done: the most urgent
  /// first, then the one due first, then the one inserted first.
  ///
  /// [unmetMask] holds the [JobRequirement.bit] of each requirement the
  /// device does not offer now. The query walks the index of the pick and
  /// stops at [limit] without sorting, so it costs the same with ten
  /// thousand jobs ready as with ten.
  List<JobId> ready({required DateTime now, required int unmetMask, required int limit}) =>
      _tables.jobsQueries.ready(now: now, unmet: unmetMask, count: limit);

  /// Up to [limit] queued jobs of the kinds [names] due at [now], none of
  /// whose requirements is in [unmetMask], whose dependencies are all
  /// done, in the order of [ready].
  ///
  /// A wake of the system runs the background kinds only: the others need
  /// the services, which only the app starts.
  List<JobId> readyAmong({
    required List<JobName> names,
    required DateTime now,
    required int unmetMask,
    required int limit,
  }) {
    if (names.isEmpty) return const [];
    final rows = _tables.database.select(
      'SELECT j.id FROM jobs_jobs AS j '
      'INDEXED BY jobs_jobs_state_priority_next_run_at_index '
      "WHERE j.state = 'queued' AND j.next_run_at <= ? "
      'AND (j.requirements & ?) = 0 '
      'AND j.name IN (SELECT value FROM json_each(?)) '
      'AND NOT EXISTS (SELECT 1 FROM jobs_dependencies AS d '
      'JOIN jobs_jobs AS p ON p.id = d.depends_on '
      "WHERE d.job = j.id AND p.state != 'done') "
      'ORDER BY j.priority, j.next_run_at, j.id LIMIT ?',
      [
        now.microsecondsSinceEpoch,
        unmetMask,
        jsonEncode([for (final name in names) name.value]),
        limit,
      ],
    );
    return [for (final row in rows) JobId(row.values.first! as int)];
  }

  /// For each set of requirements among the queued jobs of the kinds
  /// [names] whose dependencies are all done: the earliest time one is
  /// due, and whether one of `JobPriority.high` is due at [now].
  List<JobWake> wakesAmong({required List<JobName> names, required DateTime now}) {
    if (names.isEmpty) return const [];
    final rows = _tables.database.select(
      'SELECT j.requirements, min(j.next_run_at), max(j.priority = 0 AND j.next_run_at <= ?) '
      'FROM jobs_jobs AS j '
      "WHERE j.state = 'queued' "
      'AND j.name IN (SELECT value FROM json_each(?)) '
      'AND NOT EXISTS (SELECT 1 FROM jobs_dependencies AS d '
      'JOIN jobs_jobs AS p ON p.id = d.depends_on '
      "WHERE d.job = j.id AND p.state != 'done') "
      'GROUP BY j.requirements ORDER BY j.requirements',
      [
        now.microsecondsSinceEpoch,
        jsonEncode([for (final name in names) name.value]),
      ],
    );
    return [
      for (final row in rows)
        JobWake(
          requires: [
            for (final requirement in JobRequirement.values)
              if ((row.values[0]! as int) & requirement.bit != 0) requirement,
          ],
          at: DateTime.fromMicrosecondsSinceEpoch(row.values[1]! as int, isUtc: true),
          isExpedited: row.values[2] == 1,
        ),
    ];
  }

  /// The first time after [now] a queued job is due, `null` when none is,
  /// so that the caller sets one timer instead of polling.
  DateTime? nextDue(DateTime now) => _tables.jobsQueries.nextDue(now);

  /// Whether a queued job requires [requirement], so that the caller stops
  /// following a requirement no job needs anymore.
  bool anyQueuedRequiring(JobRequirement requirement) => _tables.jobsQueries.queuedRequiring(requirement.bit) != null;

  /// Whether the job [from] waits for [target], directly or through other
  /// jobs, or is it.
  ///
  /// The caller asks it before it makes [target] wait for [from]: a yes
  /// means the new dependency would close a loop, and neither job would
  /// ever run.
  bool reaches({required JobId target, required JobId from}) =>
      _tables.jobsQueries.reaches(start: from, target: target) != null;

  /// The jobs [id] waits for directly that failed or were cancelled.
  List<JobId> stoppedDependencies(JobId id) => _tables.jobsQueries.stoppedDependencies(id);

  /// The periodic jobs queued or running: those with an interval that
  /// still hold their key.
  List<JobRow> activePeriodic() => _tables.jobs.where((o) => o.activeKey.isNotNull()..interval.isNotNull()).get();

  /// The jobs still marked running: at start, the ones the last launch
  /// left behind when it was killed, and the ones another engine runs.
  List<JobRow> running() => _tables.jobs.where((o) => o.state.eq(JobState.running)).get();

  /// Inserts [draft], waiting for the jobs of [after], and answers its id.
  ///
  /// The job and its dependencies are written in one transaction. A job of
  /// [after] listed twice is kept once. Throws a
  /// `DatabaseWriteRejectedError` when another job queued or running holds
  /// the `activeKey` of [draft].
  JobId insert({required JobRowDraft draft, required List<JobId> after}) => _tables.transaction(() {
    final id = _tables.jobs.insert(draft).orThrow().id;
    _insertDependencies(job: id, after: after);
    return id;
  });

  /// Makes [job] wait for the jobs of [after] too. A dependency it already
  /// had is kept once.
  void addDependencies({required JobId job, required List<JobId> after}) =>
      _tables.transaction(() => _insertDependencies(job: job, after: after));

  void _insertDependencies({required JobId job, required List<JobId> after}) {
    for (final dependency in after) {
      _tables.dependencies.upsert(DependencyRow(job: job, dependsOn: dependency));
    }
  }

  /// Marks [row] as running its next attempt at [now], leased to [owner]
  /// until [leaseUntil], records that attempt as running, and answers its
  /// id.
  ///
  /// Answers `null`, and writes nothing, when the job is no longer queued:
  /// another engine started it first.
  AttemptId? startAttempt({required JobRow row, required DateTime now, String? owner, DateTime? leaseUntil}) {
    final number = row.attempts + 1;
    return _tables.transaction(() {
      final claimed = _tables.jobs
          .where((o) => o.id.eq(row.id)..state.eq(JobState.queued))
          .update(
            (o) => o
              ..state(JobState.running)
              ..attempts(number)
              ..progress(null)
              ..leaseOwner(owner)
              ..leaseUntil(leaseUntil)
              ..updatedAt(now),
          )
          .orThrow();
      if (claimed == 0) return null;
      return _tables.attempts
          .insert(AttemptRowDraft(job: row.id, number: number, startedAt: now, result: JobAttemptResult.running))
          .orThrow()
          .id;
    });
  }

  /// Pushes the lease of the running job [id] held by [owner] back to
  /// [until], and answers whether [owner] still held it.
  bool renewLease({required JobId id, required String owner, required DateTime until}) =>
      _tables.jobs
          .where(
            (o) => o.id.eq(id)
              ..leaseOwner.eq(owner)
              ..state.eq(JobState.running),
          )
          .update((o) => o.leaseUntil(until))
          .orThrow() ==
      1;

  /// Whether [owner] holds the lease of the running job [id].
  bool isLeasedTo({required JobId id, required String owner}) =>
      _tables.jobs
          .where(
            (o) => o.id.eq(id)
              ..leaseOwner.eq(owner)
              ..state.eq(JobState.running),
          )
          .count() ==
      1;

  /// Ends the attempt [id] at [now] with [result], and the type and the
  /// message of [error] when there is one.
  void endAttempt({required AttemptId id, required JobAttemptResult result, required DateTime now, JobError? error}) {
    _tables.attempts.updateByKey(
      key: id,
      values: (o) => o
        ..result(result)
        ..endedAt(now)
        ..errorType(error?.type)
        ..errorMessage(error?.message),
    );
  }

  /// Marks the attempts of the job [id] still running as interrupted at
  /// [now]: the last launch stopped while they ran.
  void interruptAttempts({required JobId id, required DateTime now}) {
    _tables.attempts
        .where((o) => o.job.eq(id)..result.eq(JobAttemptResult.running))
        .update(
          (o) => o
            ..result(JobAttemptResult.interrupted)
            ..endedAt(now),
        );
  }

  /// Puts the job [id] back in the queue as if its attempt [attempt] never
  /// started: [attempts] attempts, no row for the attempt, no lease, and
  /// [interruptions] as its count of attempts the system stopped in a row
  /// when given.
  void putBack({
    required JobId id,
    required AttemptId attempt,
    required int attempts,
    required DateTime now,
    int? interruptions,
  }) {
    _tables.transaction(() {
      _tables.attempts.deleteEach([attempt]);
      _tables.jobs.updateByKey(
        key: id,
        values: (o) {
          o
            ..state(JobState.queued)
            ..attempts(attempts)
            ..progress(null)
            ..leaseOwner(null)
            ..leaseUntil(null)
            ..updatedAt(now);
          if (interruptions != null) {
            o.interruptions(interruptions);
          }
          return o;
        },
      );
    });
  }

  /// Queues the job [id] again, due [at], with [error] as its last error,
  /// without a lease or interruptions, [attempts] as its count of attempts
  /// and [idempotencyKey] as its key when given, as for the next run of a
  /// periodic job.
  void requeue({
    required JobId id,
    required DateTime at,
    required DateTime now,
    JobError? error,
    int? attempts,
    String? idempotencyKey,
  }) {
    _tables.jobs.updateByKey(
      key: id,
      values: (o) {
        o
          ..state(JobState.queued)
          ..nextRunAt(at)
          ..progress(null)
          ..error(error)
          ..leaseOwner(null)
          ..leaseUntil(null)
          ..interruptions(0)
          ..updatedAt(now);
        if (attempts != null) {
          o.attempts(attempts);
        }
        if (idempotencyKey != null) {
          o.idempotencyKey(idempotencyKey);
        }
        return o;
      },
    );
  }

  /// Ends the job [id] in [state] at [now], with [error] as its last error,
  /// and frees its key for the next job.
  void finish({required JobId id, required JobState state, required DateTime now, JobError? error}) {
    _tables.jobs.updateByKey(
      key: id,
      values: (o) => o
        ..state(state)
        ..activeKey(null)
        ..progress(null)
        ..error(error)
        ..leaseOwner(null)
        ..leaseUntil(null)
        ..interruptions(0)
        ..finishedAt(now)
        ..updatedAt(now),
    );
  }

  /// Cancels at [now], with [error], every queued job that waits for [id],
  /// directly or through other jobs, and answers their ids.
  ///
  /// A job of the chain that is running or already ended stays as it is.
  /// Answers an empty list, and writes nothing, when no queued job waits.
  List<JobId> cancelWaiting({required JobId id, required DateTime now, required JobError error}) {
    final waiting = _tables.jobsQueries.waitingFor(id);
    if (waiting.isEmpty) return const [];
    final cancelled = _tables.jobs
        .where((o) => o.id.isIn(waiting)..state.eq(JobState.queued))
        .select((o) => o.id)
        .get();
    if (cancelled.isEmpty) return const [];
    _tables.jobs
        .where((o) => o.id.isIn(cancelled))
        .update(
          (o) => o
            ..state(JobState.cancelled)
            ..activeKey(null)
            ..error(error)
            ..finishedAt(now)
            ..updatedAt(now),
        );
    return cancelled;
  }

  /// Queues the ended [row] again as if it were new: no attempt, no error,
  /// due [now], its key held again.
  ///
  /// Throws a `DatabaseWriteRejectedError` when another job queued or
  /// running holds the key of [row].
  void retry({required JobRow row, required DateTime now}) {
    _tables.jobs.updateByKey(
      key: row.id,
      values: (o) => o
        ..state(JobState.queued)
        ..attempts(0)
        ..nextRunAt(now)
        ..activeKey(row.key)
        ..error(null)
        ..finishedAt(null)
        ..updatedAt(now),
    );
  }

  /// Sets how far the running attempt of the job [id] went, from 0 to 1,
  /// unless another engine than [owner] holds it now.
  void setProgress({required JobId id, required double progress, String? owner}) {
    _tables.jobs
        .where((o) {
          o.id.eq(id);
          if (owner != null) {
            o.leaseOwner.eq(owner);
          }
          return o;
        })
        .update((o) => o.progress(progress));
  }

  /// Gives the periodic job [id] a new [interval], [priority],
  /// [requirements] and retry columns at [now], keeping its next run.
  void setPeriodic({
    required JobId id,
    required Duration interval,
    required JobPriority priority,
    required List<JobRequirement> requirements,
    required int maxAttempts,
    required Duration retryFirst,
    required Duration retryMax,
    required DateTime now,
  }) {
    _tables.jobs.updateByKey(
      key: id,
      values: (o) => o
        ..interval(interval)
        ..priority(priority)
        ..requirements(requirements)
        ..maxAttempts(maxAttempts)
        ..retryFirst(retryFirst)
        ..retryMax(retryMax)
        ..updatedAt(now),
    );
  }

  /// Deletes the jobs that ended before [before], and the attempts that
  /// started before it, and answers how many jobs were deleted.
  ///
  /// A queued or running job is never deleted, however old. Deleting a job
  /// deletes its attempts and its dependencies with it.
  int purge(DateTime before) => _tables.transaction(() {
    final jobs = _tables.jobs
        .where((o) => o.state.isIn(const [JobState.done, JobState.failed, JobState.cancelled])..finishedAt.lt(before))
        .delete()
        .orThrow();
    _tables.attempts.where((o) => o.startedAt.lt(before)).delete();
    return jobs;
  });

  /// A number that changes each time another connection, such as another
  /// engine on the same file, commits a write.
  int dataVersion() => _tables.database.select('PRAGMA data_version').single.values.single! as int;

  /// Releases the lease of the database this DAO holds. The database itself
  /// closes with the last lease of the app. Calling it twice does nothing.
  void close() => _tables.close();
}
