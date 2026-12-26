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
import 'package:fiber_services/src/jobs/definition/options/retry_policy.dart';
import 'package:fiber_services/src/jobs/lease/lease_owner.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/feed/jobs_feed.dart';
import 'package:fiber_services/src/jobs/storage/jobs_dao.dart';
import 'package:fiber_services/src/jobs/storage/schema/attempt_id.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:meta/meta.dart';

/// The saved jobs as the engine reads and writes them: the reads of [dao]
/// as they are, and each write of [dao] told to [feed], so that the
/// observables of `Jobs` read again after it.
///
/// It decides nothing: the engine says what to write, and [dao] how.
///
/// Each attempt it starts is leased to [owner] for [leaseTtl], pushed back
/// with [renew] while it runs, so that two engines on the same database
/// never run the same job at once.
@internal
final class JobStore {
  /// How long a lease lasts without being renewed.
  static const Duration defaultLeaseTtl = Duration(seconds: 60);

  /// The reads and writes of the tables of the jobs.
  final JobsDao dao;

  /// What tells the streams of the writes.
  final JobsFeed feed;

  /// The engine the attempts started here are leased to.
  final LeaseOwner owner;

  /// How long a lease lasts without being renewed.
  final Duration leaseTtl;

  /// The store of [dao], whose writes go to [feed], leasing the attempts
  /// it starts to [owner] for [leaseTtl].
  JobStore({required this.dao, required this.feed, required this.owner, this.leaseTtl = defaultLeaseTtl});

  /// The job [id].
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when
  /// there is none.
  JobRow require(JobId id) =>
      dao.reads.key(id).get() ??
      (throw JobsException(
        code: JobsErrorCode.jobNotFound,
        message:
            'No job has the id ${id.value}: it was never enqueued, or was '
            'deleted once it was older than keepFinishedFor.',
      ));

  /// Inserts [draft], waiting for the jobs of [after], and answers its id.
  JobId insert({required JobRowDraft draft, required List<JobId> after}) {
    final id = dao.writes.insert(draft: draft, after: after);
    feed.changed();
    return id;
  }

  /// Makes [job] wait for the jobs of [after] too.
  void addDependencies({required JobId job, required List<JobId> after}) {
    dao.writes.addDependencies(job: job, after: after);
    feed.changed();
  }

  /// Marks [row] as running its next attempt at [now], leased to [owner],
  /// and answers the id of the attempt, or `null` when another engine
  /// started the job first.
  AttemptId? start({required JobRow row, required DateTime now}) {
    final attempt = dao.attempts.start(row: row, now: now, owner: owner.value, leaseUntil: now.add(leaseTtl));
    if (attempt != null) {
      feed.changed();
    }
    return attempt;
  }

  /// Pushes the lease of the running job [id] back from [now], and answers
  /// whether [owner] still holds it.
  bool renew({required JobId id, required DateTime now}) =>
      dao.leases.renew(id: id, owner: owner.value, until: now.add(leaseTtl));

  /// Whether [owner] still holds the running job [id]: an end written
  /// after another engine took the job over is dropped.
  bool holds(JobId id) => dao.leases.isLeasedTo(id: id, owner: owner.value);

  /// Ends the attempt [id] at [now] with [result] and [error].
  void endAttempt({required AttemptId id, required JobAttemptResult result, required DateTime now, JobError? error}) {
    dao.attempts.end(id: id, result: result, now: now, error: error);
    feed.changed();
  }

  /// Marks the attempts of [id] still running as interrupted at [now]: the
  /// last launch stopped while they ran.
  void interruptAttempts({required JobId id, required DateTime now}) {
    dao.attempts.interrupt(id: id, now: now);
    feed.changed();
  }

  /// Puts the job [id] back in the queue as if its attempt [attempt] never
  /// started: [attempts] attempts, no row for the attempt, and
  /// [interruptions] attempts stopped by the system in a row when given.
  void putBack({
    required JobId id,
    required AttemptId attempt,
    required int attempts,
    required DateTime now,
    int? interruptions,
  }) {
    dao.attempts.putBack(id: id, attempt: attempt, attempts: attempts, now: now, interruptions: interruptions);
    feed.changed();
  }

  /// Queues the job [id] again, due [at], with [error] as its last error,
  /// [attempts] as its count of attempts and [idempotencyKey] as its key
  /// when given.
  void requeue({
    required JobId id,
    required DateTime at,
    required DateTime now,
    JobError? error,
    int? attempts,
    String? idempotencyKey,
  }) {
    dao.writes.requeue(id: id, at: at, now: now, error: error, attempts: attempts, idempotencyKey: idempotencyKey);
    feed.changed();
  }

  /// Ends the job [id] in [state] at [now], with [error] as its last error
  /// when it failed, and frees its key.
  void finish({required JobId id, required JobState state, required DateTime now, JobError? error}) {
    dao.writes.finish(id: id, state: state, now: now, error: error);
    feed.changed();
  }

  /// Cancels every queued job that waits for [id], directly or through
  /// other jobs, with [error], and answers their ids.
  List<JobId> cancelWaiting({required JobId id, required DateTime now, required JobError error}) {
    final cancelled = dao.writes.cancelWaiting(id: id, now: now, error: error);
    if (cancelled.isNotEmpty) {
      feed.changed();
    }
    return cancelled;
  }

  /// Queues the finished [row] again as a new job: no attempt, no error,
  /// due [now], its key held again.
  void retry({required JobRow row, required DateTime now}) {
    dao.writes.retry(row: row, now: now);
    feed.changed();
  }

  /// Sets how far the running attempt of [id] went, from 0 to 1.
  void setProgress({required JobId id, required double progress}) {
    dao.writes.setProgress(id: id, progress: progress, owner: owner.value);
    feed.changed();
  }

  /// Gives the periodic job [id] the [interval], [priority],
  /// [requirements] and retry [policy] of its task of now, at [now].
  void setPeriodic({
    required JobId id,
    required Duration interval,
    required JobPriority priority,
    required List<JobRequirement> requirements,
    required RetryPolicy policy,
    required DateTime now,
  }) {
    dao.writes.setPeriodic(
      id: id,
      interval: interval,
      priority: priority,
      requirements: requirements,
      maxAttempts: policy.attempts,
      retryFirst: policy.first,
      retryMax: policy.max,
      now: now,
    );
    feed.changed();
  }

  /// Deletes the jobs that ended before [before], and the attempts that
  /// started before it, and answers how many jobs were deleted.
  int purge(DateTime before) {
    final deleted = dao.writes.purge(before);
    if (deleted > 0) {
      feed.changed();
    }
    return deleted;
  }
}
