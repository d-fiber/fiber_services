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
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/schema/attempt_id.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';

/// The writes of the attempts of the jobs: an attempt started, ended,
/// marked interrupted, or undone as if it never started.
///
/// ```dart
/// final attempt = dao.attempts.start(row: row, now: now);
/// ```
final class AttemptWrites {
  final JobsTables _tables;

  /// The writes of the attempts in [_tables].
  AttemptWrites(this._tables);

  /// Marks [row] as running its next attempt at [now], leased to [owner]
  /// until [leaseUntil], records that attempt as running, and answers its
  /// id.
  ///
  /// Answers `null`, and writes nothing, when the job is no longer queued:
  /// another engine started it first.
  AttemptId? start({required JobRow row, required DateTime now, String? owner, DateTime? leaseUntil}) {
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

  /// Ends the attempt [id] at [now] with [result], and the type and the
  /// message of [error] when there is one.
  void end({required AttemptId id, required JobAttemptResult result, required DateTime now, JobError? error}) {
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
  void interrupt({required JobId id, required DateTime now}) {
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
}
