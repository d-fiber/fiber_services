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
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/scheduling/job_wake.dart';
import 'package:fiber_services/src/jobs/storage/schema/attempt_row.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';

/// The reads of the tables of the jobs: a job by its id or its key, the
/// jobs in a state, the ready ones in the order of the pick, the wakes the
/// background jobs need, and the dependencies between jobs.
///
/// A selector names the jobs, its operation reads them:
///
/// ```dart
/// dao.reads.key(id).get();
/// dao.reads.state(JobState.queued).count();
/// dao.reads.attempts(id).get();
/// dao.reads.running.get();
/// final ready = dao.reads.ready(now: DateTime.utc(2026, 5, 4), unmetMask: 0, limit: 4);
/// ```
final class JobReads {
  final JobsTables _tables;

  /// The reads of [_tables].
  JobReads(this._tables);

  /// The job [id]: `get()` is `null` when there is none.
  KeySelection<JobRow> key(JobId id) => KeySelection.of(_tables.jobs.key(id));

  /// The job queued or running that holds [key]: `get()` is `null` when
  /// none does.
  ///
  /// The column `active_key` is unique, so there is one such job at most.
  KeySelection<JobRow> active(JobKey key) => _JobAtFirst(tables: _tables, query: _tables.jobs.where((o) => o.activeKey.eq(key)));

  /// The job inserted last with [key], ended or not: `get()` is `null` when
  /// none was.
  KeySelection<JobRow> latest(JobKey key) => _JobAtFirst(
    tables: _tables,
    query: _tables.jobs.where((o) => o.key.eq(key)).order(column: (o) => o.id, isDescending: true),
  );

  /// The jobs in [state]: the queued ones in the order [ready] picks them,
  /// the running ones in the order they were inserted, the ended ones the
  /// latest ended first. `count()` counts them on the index without reading
  /// the rows.
  ListSelection<JobRow> state(JobState state) {
    final jobs = _tables.jobs.where((o) => o.state.eq(state));
    return switch (state) {
      JobState.queued =>
        jobs.order(column: (o) => o.priority).order(column: (o) => o.nextRunAt).order(column: (o) => o.id),
      JobState.running => jobs.order(column: (o) => o.id),
      JobState.done || JobState.failed || JobState.cancelled =>
        jobs.order(column: (o) => o.finishedAt, isDescending: true).order(column: (o) => o.id, isDescending: true),
    };
  }

  /// The attempts of the job [id], the first one first.
  ListSelection<AttemptRow> attempts(JobId id) =>
      _tables.attempts.where((o) => o.job.eq(id)).order(column: (o) => o.number);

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
  ListSelection<JobRow> get periodic => _tables.jobs.where((o) => o.activeKey.isNotNull()..interval.isNotNull());

  /// The jobs still marked running: at start, the ones the last launch
  /// left behind when it was killed, and the ones another engine runs.
  ListSelection<JobRow> get running => _tables.jobs.where((o) => o.state.eq(JobState.running));
}

/// The first job a query reads, when the query reads one job at most: the
/// job a unique column holds, or the latest job of an ordered query.
final class _JobAtFirst extends KeySelection<JobRow> {
  final JobsTables _tables;
  final QueryBase<JobRow, Object?, Object?, Object?> _query;

  const _JobAtFirst({required JobsTables tables, required QueryBase<JobRow, Object?, Object?, Object?> query}) : _tables = tables, _query = query;

  @override
  JobRow? get() => _query.first();

  @override
  JobRow require() => get() ?? (throw StateError('No job matches the selection.'));

  @override
  Stream<JobRow?> stream() => _query.stream().map((rows) => rows.firstOrNull);

  @override
  int count() => get() == null ? 0 : 1;

  @override
  bool exists() => get() != null;

  @override
  void delete() {
    if (get() case final row?) {
      _tables.jobs.key(row.id).delete().orThrow();
    }
  }
}
