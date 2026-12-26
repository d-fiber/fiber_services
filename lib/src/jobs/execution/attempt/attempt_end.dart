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

import 'package:fiber_services/src/jobs/definition/task/job_outcome.dart';
import 'package:fiber_services/src/jobs/execution/attempt/error_description.dart';
import 'package:fiber_services/src/jobs/execution/attempt/worker_crash.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error_kind.dart';
import 'package:meta/meta.dart';

/// How a running attempt stopped, before the queue reads what it means
/// for its job.
///
/// An attempt ends in one of three ways: its task answered done, it
/// answered fail, or it met a setback the job gets over by trying again
/// while it has attempts left, a [RetryableEnd].
@internal
sealed class AttemptEnd {
  const AttemptEnd();

  /// The end of an attempt whose task answered [outcome].
  factory AttemptEnd.answered(JobOutcome outcome) => switch (outcome) {
    JobDone() => const AttemptDone(),
    JobRetry(:final after) => AttemptRetried(after),
    JobFailure(:final reason) => AttemptFailed(reason),
  };
}

/// The task answered `JobOutcome.done()`.
@internal
final class AttemptDone extends AttemptEnd {
  /// An attempt whose task is done.
  const AttemptDone();
}

/// The task answered `JobOutcome.fail(reason)`: the job fails for good.
@internal
final class AttemptFailed extends AttemptEnd {
  /// Why the task gave up, kept as the message of the error of its job.
  final String reason;

  /// An attempt whose task gave up for [reason].
  const AttemptFailed(this.reason);

  /// The error kept with the job and its attempt.
  JobError get error => JobError(kind: JobErrorKind.failed, message: reason);
}

/// An end after which the job is tried again, after a wait, while it has
/// attempts left.
@internal
sealed class RetryableEnd extends AttemptEnd {
  const RetryableEnd();

  /// How the attempt ended, as its row keeps it.
  JobAttemptResult get result;

  /// The error kept with the job and its attempt.
  JobError get error;

  /// The wait the task asked for before the next attempt, `null` for the
  /// wait of the retry policy of the job.
  Duration? get retryAfter => null;

  /// What the task threw, written to the log with the end, `null` when it
  /// threw nothing.
  Object? get thrown => null;

  /// Where [thrown] was thrown, `null` when the task threw nothing.
  StackTrace? get stackTrace => null;
}

/// The task answered `JobOutcome.retry()`.
@internal
final class AttemptRetried extends RetryableEnd {
  @override
  final Duration? retryAfter;

  /// An attempt whose task asked to run again [retryAfter] that long, or
  /// after the wait of its policy when it is `null`.
  const AttemptRetried(this.retryAfter);

  @override
  JobAttemptResult get result => JobAttemptResult.retried;

  @override
  JobError get error => const JobError(kind: JobErrorKind.retried);
}

/// The task threw [thrown] at [stackTrace], an error of [type] that says
/// [message].
@internal
final class AttemptThrew extends RetryableEnd {
  /// What the task threw, or what a worker isolate said of it.
  @override
  final Object thrown;

  /// The type of what it threw.
  final String type;

  /// What it said.
  final String message;

  /// Where it threw it.
  @override
  final StackTrace stackTrace;

  /// An attempt whose task threw [thrown], of [type], at [stackTrace].
  const AttemptThrew({required this.thrown, required this.type, required this.message, required this.stackTrace});

  /// An attempt whose task threw [error] at [stackTrace] in this isolate.
  AttemptThrew.of({required Object error, required this.stackTrace})
    : thrown = error,
      type = '${error.runtimeType}',
      message = describeError(error);

  @override
  JobAttemptResult get result => JobAttemptResult.thrown;

  @override
  JobError get error => JobError(kind: JobErrorKind.thrown, type: type, message: message);
}

/// The background task crashed before it answered, saying [message].
@internal
final class AttemptCrashed extends RetryableEnd {
  /// What the isolate reported when it stopped.
  final String message;

  /// The error that stopped the worker, kept as a crash, `null` when the
  /// worker was stopped on purpose.
  final WorkerCrash? crash;

  /// An attempt whose worker stopped, saying [message], because of
  /// [crash].
  const AttemptCrashed({required this.message, this.crash});

  @override
  JobAttemptResult get result => JobAttemptResult.crashed;

  @override
  JobError get error => JobError(kind: JobErrorKind.crashed, message: message);
}

/// The attempt ran longer than [timeout].
@internal
final class AttemptTimedOut extends RetryableEnd {
  /// How long it was allowed to run.
  final Duration timeout;

  /// An attempt that ran longer than [timeout].
  const AttemptTimedOut(this.timeout);

  @override
  JobAttemptResult get result => JobAttemptResult.timedOut;

  @override
  JobError get error => JobError(kind: JobErrorKind.timedOut, message: 'The attempt ran longer than $timeout.');
}

/// The system stopped the attempt [count] times in a row before it ended,
/// so it counts as a failed attempt.
@internal
final class AttemptInterrupted extends RetryableEnd {
  /// How many times in a row the system stopped the job.
  final int count;

  /// An attempt stopped by the system for the [count]th time in a row.
  const AttemptInterrupted(this.count);

  @override
  JobAttemptResult get result => JobAttemptResult.interrupted;

  @override
  JobError get error => JobError(
    kind: JobErrorKind.interrupted,
    message: 'The system stopped the attempt $count times in a row: it may not fit the time the system gives.',
  );
}
