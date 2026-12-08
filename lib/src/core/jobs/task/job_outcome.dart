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

/// How a run of a task went, as `JobTask.run` answers it.
///
/// ```dart
/// return switch (response.statusCode) {
///   200 => const JobOutcome.done(),
///   429 => JobOutcome.retry(const Duration(seconds: 30)),
///   _ => const JobOutcome.fail('The server refused the photo.'),
/// };
/// ```
sealed class JobOutcome {
  const JobOutcome();

  /// The job is done: the jobs that wait for it may run, and a periodic job
  /// runs again after its interval.
  const factory JobOutcome.done() = JobDone;

  /// The run failed for a reason that may pass: the job runs again [after]
  /// that long (the time a server asked for, for example), or as its
  /// `RetryPolicy` says when it is `null`.
  ///
  /// It counts as an attempt, so a job that always asks to retry fails once
  /// its attempts are used up.
  const factory JobOutcome.retry([Duration? after]) = JobRetry;

  /// The job failed for good, for [reason]: it is not tried again, and the
  /// jobs that wait for it are cancelled.
  ///
  /// [reason] is saved with the job, so it says what failed, never whom it
  /// was about.
  const factory JobOutcome.fail(String reason) = JobFailure;
}

/// The outcome of `JobOutcome.done()`.
final class JobDone extends JobOutcome {
  /// The job is done.
  const JobDone();
}

/// The outcome of `JobOutcome.retry()`.
final class JobRetry extends JobOutcome {
  /// How long to wait before the next attempt, `null` for the wait of the
  /// `RetryPolicy` of the job.
  final Duration? after;

  /// The job runs again [after] that long, or after the wait of its
  /// policy when it is `null`.
  const JobRetry([this.after]);
}

/// The outcome of `JobOutcome.fail()`.
final class JobFailure extends JobOutcome {
  /// Why the job failed, kept as the message of its error.
  final String reason;

  /// The job failed for good, for [reason].
  const JobFailure(this.reason);
}
