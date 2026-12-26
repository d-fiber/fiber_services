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

import 'dart:math';

import 'package:fiber_services/src/jobs/execution/attempt/attempt_end.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/running_job.dart';
import 'package:fiber_services/src/jobs/execution/engine/transitions/job_transitions.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error_kind.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:meta/meta.dart';

/// Writes what the end of an attempt means for its job: done, queued again
/// after a wait, or failed for good once its attempts are used up.
///
/// A job whose attempt was cancelled with `Jobs.cancel` ends cancelled,
/// whatever its task answered. A periodic job never ends: done or failed,
/// it is queued for its next run.
@internal
final class AttemptRecorder {
  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// The moves of the jobs.
  final JobTransitions transitions;

  /// Where the randomness of the waits comes from.
  final Random random;

  /// A recorder that writes to [store] through [transitions], and draws
  /// the randomness of the waits from [random].
  const AttemptRecorder({required this.store, required this.transitions, required this.random});

  /// Writes that the attempt of [running], started at [startedAt], ended
  /// with [end] at [now]. The caller holds the transaction.
  void record({
    required RunningJob running,
    required AttemptEnd end,
    required DateTime now,
    required DateTime startedAt,
  }) {
    if (running.isCancelRequested) {
      _endAttempt(running: running, result: JobAttemptResult.cancelled, now: now);
      transitions.end(row: running.row, state: JobState.cancelled, now: now);
      return;
    }
    switch (end) {
      case AttemptDone():
        _complete(running: running, now: now, startedAt: startedAt);
      case AttemptFailed(:final error):
        _endAttempt(running: running, result: JobAttemptResult.failed, now: now, error: error);
        transitions.failForGood(row: running.row, error: error, now: now);
      case final RetryableEnd setback:
        _retryOrFail(running: running, setback: setback, now: now);
    }
  }

  /// Puts back in the queue each job left running by an engine that is
  /// gone, as [isTakeable] tells, its attempt counted as interrupted, after
  /// the wait of its policy, or fails it once its attempts are used up.
  ///
  /// A job another engine still runs, such as a wake of the system while
  /// the app starts, is left to it.
  void recover({required DateTime now, required bool Function(JobRow row) isTakeable}) {
    for (final row in store.dao.reads.running.get()) {
      if (!isTakeable(row)) continue;
      store.dao.transaction(() {
        if (store.dao.reads.key(row.id).get() case final current?
            when current.state != JobState.running || current.leaseOwner != row.leaseOwner) {
          return;
        }
        store.interruptAttempts(id: row.id, now: now);
        const error = JobError(kind: JobErrorKind.interrupted);
        if (row.attempts >= row.maxAttempts) {
          transitions.failForGood(row: row, error: error, now: now);
          return;
        }
        final delay = row.retryPolicy.delayAfter(attempt: row.attempts, random: random);
        transitions.requeue(row: row, at: now.add(delay), now: now, error: error);
      });
    }
  }

  void _complete({required RunningJob running, required DateTime now, required DateTime startedAt}) {
    final row = running.row;
    _endAttempt(running: running, result: JobAttemptResult.done, now: now);
    row.log.done(attempt: running.number, elapsed: now.difference(startedAt));
    if (row.interval case final interval?) {
      transitions.requeue(row: row, at: now.add(interval), now: now, error: null, attempts: 0);
      return;
    }
    transitions.end(row: row, state: JobState.done, now: now);
  }

  /// Queues the job of [running] again after the wait [setback] asked for
  /// or the wait of its policy, or fails it for good once its attempts are
  /// used up.
  void _retryOrFail({required RunningJob running, required RetryableEnd setback, required DateTime now}) {
    final row = running.row;
    final error = setback.error;
    _endAttempt(running: running, result: setback.result, now: now, error: error);
    if (running.number >= row.maxAttempts) {
      transitions.failForGood(row: row, error: error, now: now, thrown: setback.thrown, stackTrace: setback.stackTrace);
      return;
    }
    final delay = setback.retryAfter ?? row.retryPolicy.delayAfter(attempt: running.number, random: random);
    row.log.retried(
      attempt: running.number,
      error: error,
      delay: delay,
      thrown: setback.thrown,
      stackTrace: setback.stackTrace,
    );
    transitions.requeue(row: row, at: now.add(delay), now: now, error: error);
  }

  void _endAttempt({
    required RunningJob running,
    required JobAttemptResult result,
    required DateTime now,
    JobError? error,
  }) => store.endAttempt(id: running.attempt, result: result, now: now, error: error);
}
