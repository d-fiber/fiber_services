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

import 'dart:async';

import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:flutter/foundation.dart';

/// Finds the running service read as [type], for `JobContext.service`.
typedef JobServiceLookup = Object Function(Type type);

/// What a running task knows of its job, and how it reports back.
///
/// A task that takes a while checks [isCancelled] between its steps, so
/// that a cancelled job stops early, and tells how far it went with
/// [progress] so that a screen can show it:
///
/// ```dart
/// for (var sent = 0; sent < chunks.length; sent++) {
///   if (context.isCancelled) {
///     return const JobOutcome.retry();
///   }
///   await send(chunks[sent]);
///   context.progress((sent + 1) / chunks.length);
/// }
/// ```
///
/// A task reads the service of its file with [service].
final class JobContext {
  /// The id of the job.
  final JobId id;

  /// Which attempt this is, from 1. A periodic job counts again from 1
  /// after each run.
  final int attempt;

  /// A key that names this run of the job, the same for each of its
  /// attempts, and new at each run of a periodic job.
  ///
  /// An attempt can do its work and stop before the queue saves that it
  /// is done: the process was killed, the phone turned off. The job then
  /// runs again. Send this key with what the task changes, so that the
  /// server applies it once, however many attempts send it:
  ///
  /// ```dart
  /// @override
  /// Future<JobOutcome> run(JobContext context) async {
  ///   final response = await client.post(
  ///     uploads,
  ///     headers: {'Idempotency-Key': context.idempotencyKey},
  ///     body: photo,
  ///   );
  ///   return response.statusCode < 300 ? const JobOutcome.done() : const JobOutcome.retry();
  /// }
  /// ```
  final String idempotencyKey;
  final DateTime? _deadline;
  final ValueChanged<double> _onProgress;
  final Type? _serviceType;
  final JobServiceLookup? _services;
  final Completer<void> _cancelled = Completer<void>();
  bool _isOver = false;

  /// The context of the [attempt]th attempt of the job [id] in its run
  /// [idempotencyKey], whose task reads the service `serviceType` through
  /// `services`, and must end before `deadline` when the system gave one.
  @internal
  JobContext({
    required this.id,
    required this.attempt,
    required this.idempotencyKey,
    required this._onProgress,
    this._serviceType,
    this._services,
    this._deadline,
  });

  /// The time left before the system stops the app, when the system woke
  /// it to run the job; `null` while the app runs as usual.
  ///
  /// A task that works in steps stops starting new ones once too little is
  /// left, and answers `retry`: the job runs again at the next wake, with
  /// the same [idempotencyKey].
  ///
  /// ```dart
  /// for (final chunk in chunks) {
  ///   if (context.remaining case final left? when left < const Duration(seconds: 5)) {
  ///     return const JobOutcome.retry();
  ///   }
  ///   await send(chunk);
  /// }
  /// ```
  Duration? get remaining {
    final deadline = _deadline;
    if (deadline == null) return null;
    final left = deadline.difference(DateTime.now().toUtc());
    return left.isNegative ? Duration.zero : left;
  }

  /// The service of the file that declares the task, read as its contract
  /// [T]: the same object the app uses, or the fake a test registered.
  ///
  /// A job is the work of one service, so it reads that service only, not
  /// any other: [T] is the contract of the `@Service` of its file.
  ///
  /// ```dart
  /// @Job(name: 'daily_backup')
  /// final class DailyBackup extends JobTask {
  ///   const DailyBackup();
  ///
  ///   @override
  ///   Duration? get every => const Duration(days: 1);
  ///
  ///   @override
  ///   Future<JobOutcome> run(JobContext context) async {
  ///     await context.service<BackupService>().backUp();
  ///     return const JobOutcome.done();
  ///   }
  /// }
  /// ```
  ///
  /// Jobs start once every service is created; a lazy service is created
  /// the first time a task reads it. The build refuses another type, and a
  /// task with `isBackground: true`, which runs away from the services.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.serviceUnavailable`
  /// for another type, in a background task, or when the queue was started
  /// without the services.
  T service<T extends Object>() {
    final services = _services;
    final serviceType = _serviceType;
    if (services == null || serviceType == null || serviceType != T) {
      throw JobsException(
        code: JobsErrorCode.serviceUnavailable,
        message: switch (serviceType) {
          _ when serviceType != null && serviceType != T =>
            'A job reads the service of its file only: $serviceType, not $T.',
          null => 'The file of this job declares no service, so it has none to read as $T.',
          _ =>
            'The service $T is not available here: a background task does not '
                'see the services, and the queue reads them only once FiberServices '
                'started it.',
        },
      );
    }
    return services(serviceType) as T;
  }

  /// Whether the task should stop: the job was cancelled with
  /// `Jobs.cancel`, its timeout passed, or the queue was stopped. What the
  /// task answers afterwards is ignored.
  bool get isCancelled => _cancelled.isCompleted;

  /// Completes when [isCancelled] turns true, for a task that waits on
  /// something it can abandon.
  ///
  /// ```dart
  /// await Future.any([download, context.cancelled]);
  /// ```
  Future<void> get cancelled => _cancelled.future;

  /// Tells how far the task went, from 0 to 1, read back in
  /// `JobInfo.progress`.
  ///
  /// A value out of these bounds is taken as the closest bound.
  void progress(double fraction) {
    if (_isOver || isCancelled || fraction.isNaN) return;
    _onProgress(fraction.clamp(0, 1).toDouble());
  }

  /// Asks the task to stop: [isCancelled] turns true.
  @internal
  void cancel() {
    if (!_cancelled.isCompleted) {
      _cancelled.complete();
    }
  }

  /// Ends the attempt: [progress] is ignored from now on.
  @internal
  void end() => _isOver = true;
}
