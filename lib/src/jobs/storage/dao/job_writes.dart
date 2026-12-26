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

import 'package:fiber_services/gen/database/jobs.tables.g.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_error_updates.dart';
import 'package:fiber_services/src/jobs/storage/schema/dependency_row.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';

/// The writes of the jobs and their dependencies: a job inserted, queued
/// again, ended, cancelled with the jobs that wait for it, or deleted once
/// old.
///
/// ```dart
/// final id = dao.writes.insert(draft: draft, after: const []);
/// ```
final class JobWrites {
  final JobsTables _tables;

  /// The writes of [_tables].
  JobWrites(this._tables);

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
      _tables.dependencies.save(DependencyRow(job: job, dependsOn: dependency));
    }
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
    _tables.jobs.key(id).update((o) {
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
    });
  }

  /// Ends the job [id] in [state] at [now], with [error] as its last error,
  /// and frees its key for the next job.
  void finish({required JobId id, required JobState state, required DateTime now, JobError? error}) {
    _tables.jobs
        .key(id)
        .update(
          (o) => o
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
    _tables.jobs
        .key(row.id)
        .update(
          (o) => o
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
    _tables.jobs
        .key(id)
        .update(
          (o) => o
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
}
