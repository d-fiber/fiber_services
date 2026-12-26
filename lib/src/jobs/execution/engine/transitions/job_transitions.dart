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

import 'package:fiber_services/src/jobs/execution/engine/transitions/dependency_failure.dart';
import 'package:fiber_services/src/jobs/execution/requirements/requirement_follower.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:fiber_services/src/jobs/support/random_uuid.dart';
import 'package:meta/meta.dart';

/// The moves of a job once it was enqueued: queued again for a later
/// attempt or run, or ended done, failed or cancelled, the jobs that wait
/// for it cancelled with it unless it is done.
///
/// Each move is written to [store]; the caller makes the moves atomic.
@internal
final class JobTransitions {
  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// The requirements followed, which a job queued again needs.
  final RequirementFollower requirements;

  /// The moves written to [store], whose queued jobs have their
  /// requirements followed by [requirements].
  const JobTransitions({required this.store, required this.requirements});

  /// Queues [row] again, due [at], with [error] as its last error, and its
  /// count of attempts set to [attempts] when given, as for the next run of
  /// a periodic job, which gets a new idempotency key.
  void requeue({
    required JobRow row,
    required DateTime at,
    required DateTime now,
    required JobError? error,
    int? attempts,
  }) {
    store.requeue(
      id: row.id,
      at: at,
      now: now,
      error: error,
      attempts: attempts,
      idempotencyKey: attempts == 0 ? randomUuid() : null,
    );
    requirements.follow(row.requirements);
  }

  /// Ends [row] in [state] at [now], with [error] as its last error, and
  /// cancels the jobs that wait for it unless it is done.
  void end({required JobRow row, required JobState state, required DateTime now, JobError? error}) {
    store.finish(id: row.id, state: state, now: now, error: error);
    if (state == JobState.done) return;
    final waiting = store.cancelWaiting(id: row.id, now: now, error: dependencyFailureOf(row.id));
    if (state == JobState.cancelled) {
      row.log.cancelled(waiting.length);
    }
  }

  /// Fails [row] for good with [error], what its last attempt [thrown] at
  /// [stackTrace] written to the log, or queues it for its next run when it
  /// is periodic, its attempts counted from 0 again.
  void failForGood({
    required JobRow row,
    required JobError error,
    required DateTime now,
    Object? thrown,
    StackTrace? stackTrace,
  }) {
    row.log.failed(error: error, thrown: thrown, stackTrace: stackTrace);
    if (row.interval case final interval?) {
      requeue(row: row, at: now.add(interval), now: now, error: error, attempts: 0);
      return;
    }
    end(row: row, state: JobState.failed, now: now, error: error);
  }
}
