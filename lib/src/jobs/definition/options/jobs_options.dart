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

import 'package:fiber_services/src/jobs/definition/options/job_workers.dart';
import 'package:fiber_services/src/jobs/definition/options/retry_policy.dart';
import 'package:flutter/foundation.dart';

/// How the queue runs its jobs, as `FiberServices.initialize(jobs:)` and
/// `Jobs.initialize(options:)` take them.
///
/// ```dart
/// await FiberServices.initialize(
///   jobs: const JobsOptions(concurrency: 3, timeout: Duration(minutes: 2)),
/// );
/// ```
@immutable
final class JobsOptions {
  /// How many jobs run at the same time, at least 1.
  ///
  /// The jobs share the network and the processor of the app: two at a
  /// time keeps an upload from waiting behind another one without slowing
  /// the screens.
  final int concurrency;

  /// The retry policy of a job enqueued without one.
  final RetryPolicy retry;

  /// How long a task may run when its `JobTask.timeout` is `null`; `null`
  /// to let every task run as long as it takes.
  ///
  /// When it passes, `JobContext.isCancelled` turns true and the attempt
  /// counts as failed with `JobErrorKind.timedOut`, then is retried as
  /// after an error. A task that never checks its context keeps running
  /// until it returns, and the job does not start again before that.
  final Duration? timeout;

  /// How long a finished job and its attempts stay readable. Older ones
  /// are forgotten when the queue starts.
  final Duration keepFinishedFor;

  /// How many background tasks, `@Job(name: 'name', isBackground: true)`, may
  /// run at the same time.
  final JobWorkers workers;

  /// What runs once in the background before the first background task,
  /// `null` for nothing.
  ///
  /// ```dart
  /// const JobsOptions(workerSetup: setUpHttpClient);
  /// ```
  final JobWorkerSetup? workerSetup;

  /// The options of an app, each one left out set to its default.
  const JobsOptions({
    this.concurrency = 2,
    this.retry = const RetryPolicy.exponential(),
    this.timeout = const Duration(minutes: 10),
    this.keepFinishedFor = const Duration(days: 7),
    this.workers = const JobWorkers.auto(),
    this.workerSetup,
  });

  /// Whether every option is in its bounds: a [concurrency] of at least 1,
  /// a valid [retry], a positive [timeout] and [keepFinishedFor], and
  /// valid [workers].
  bool get isValid =>
      concurrency >= 1 && retry.isValid && _isTimeoutValid && keepFinishedFor > Duration.zero && workers.isValid;

  bool get _isTimeoutValid => switch (timeout) {
    null => true,
    final timeout => timeout > Duration.zero,
  };
}
