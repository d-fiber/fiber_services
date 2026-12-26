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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:flutter/foundation.dart';

/// A job as the reads of `Jobs` give it: what it is, where it is, and how
/// its last attempt went, to show it on a screen.
///
/// It does not hold the parameters of the task: a screen shows the state
/// of an upload, not the photo it sends.
///
/// ```dart
/// Jobs.byId(id).stream.listen((job) {
///   if (job?.state == JobState.failed) {
///     showError(job!.error);
///   }
/// });
/// ```
@immutable
final class JobInfo with Parity {
  /// The id the queue gave the job.
  final JobId id;

  /// The `@Job` name of its task.
  final JobName name;

  /// Where the job is in its life.
  final JobState state;

  /// How urgent the job is.
  final JobPriority priority;

  /// How many attempts started, the running one included, from 0 for a
  /// job that never ran. A periodic job counts again from 0 after each
  /// run.
  final int attempts;

  /// How many attempts the job gets before it fails for good, from its
  /// `RetryPolicy`.
  final int maxAttempts;

  /// When the job may run next, in UTC: when it was enqueued or asked to
  /// run, after its delay once an attempt failed, or after its interval
  /// for a periodic job. A finished job keeps the time of its last run.
  final DateTime nextRunAt;

  /// What the device must offer before an attempt starts, each once, in
  /// the order of [JobRequirement.values], so that two jobs with the same
  /// requirements compare equal:
  ///
  /// ```dart
  /// if (job.requirements.contains(JobRequirement.charging)) {
  ///   showPlugInHint();
  /// }
  /// ```
  final List<JobRequirement> requirements;

  /// The key that keeps the job unique, `null` without one.
  final JobKey? key;

  /// How long after each run a periodic job runs again, `null` for a job
  /// that runs once.
  final Duration? interval;

  /// What went wrong in the last attempt that did not end with
  /// `JobOutcome.done()`, `null` when none did since the job was enqueued
  /// or last retried.
  final JobError? error;

  /// The last value the running attempt gave to `JobContext.progress`,
  /// from 0 to 1, `null` when it gave none or no attempt runs.
  final double? progress;

  /// When the job was enqueued, in UTC.
  final DateTime createdAt;

  /// When the job last changed, in UTC.
  final DateTime updatedAt;

  /// When the job ended, in UTC, `null` while it is queued or runs.
  final DateTime? finishedAt;

  /// The job [id], of the kind [name], in [state].
  const JobInfo({
    required this.id,
    required this.name,
    required this.state,
    required this.priority,
    required this.attempts,
    required this.maxAttempts,
    required this.nextRunAt,
    required this.requirements,
    required this.createdAt,
    required this.updatedAt,
    this.key,
    this.interval,
    this.error,
    this.progress,
    this.finishedAt,
  });

  @override
  void props(ParityProps props) => props
    ..value(name: 'id', value: id)
    ..value(name: 'name', value: name)
    ..value(name: 'state', value: state)
    ..value(name: 'priority', value: priority)
    ..value(name: 'attempts', value: attempts)
    ..value(name: 'maxAttempts', value: maxAttempts)
    ..value(name: 'nextRunAt', value: nextRunAt)
    ..value(name: 'requirements', value: requirements)
    ..value(name: 'key', value: key)
    ..value(name: 'interval', value: interval)
    ..value(name: 'error', value: error)
    ..value(name: 'progress', value: progress)
    ..value(name: 'createdAt', value: createdAt)
    ..value(name: 'updatedAt', value: updatedAt)
    ..value(name: 'finishedAt', value: finishedAt);

  @override
  String toString() =>
      'JobInfo(${id.value}, ${name.value}, ${state.name}, '
      'attempts: $attempts/$maxAttempts)';
}
