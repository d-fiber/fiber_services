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

import 'package:fiber_services/src/core/jobs/exception/jobs_error_code.dart';
import 'package:fiber_services/src/core/jobs/exception/jobs_exception.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/core/jobs/options/retry_policy.dart';
import 'package:fiber_services/src/core/jobs/requirement/job_requirements.dart';
import 'package:fiber_services/src/core/jobs/task/job_task.dart';
import 'package:meta/meta.dart';

/// What `Jobs.enqueue` and the periodic kinds of the registry ask the
/// queue to keep.
@internal
final class JobRequest {
  /// What the job does.
  final JobTask task;

  /// How urgent it is.
  final JobPriority priority;

  /// Its retry policy, `null` for the one of the options.
  final RetryPolicy? retry;

  /// What the device must offer before an attempt starts, each once.
  final List<JobRequirement> requires;

  /// The jobs it waits for, each once.
  final List<JobId> after;

  /// The key that keeps it unique, `null` without one.
  final JobKey? unique;

  /// When it may run first, `null` for now.
  final DateTime? runAt;

  /// How long after each run it runs again, `null` for a job that runs
  /// once.
  final Duration? interval;

  /// A request to run [task].
  const JobRequest({
    required this.task,
    required this.priority,
    required this.retry,
    required this.requires,
    required this.after,
    required this.unique,
    required this.runAt,
    required this.interval,
  });

  /// A request to run [task] once, at [runAt] or now, after the jobs of
  /// [after], as the getters of [task] say.
  ///
  /// A job or a requirement listed twice counts once.
  JobRequest.once({
    required this.task,
    required List<JobId> after,
    required this.runAt,
  }) : priority = task.priority,
       retry = task.retry,
       requires = task.requires.toSet().toList(),
       after = after.toSet().toList(),
       unique = task.unique,
       interval = null;

  /// A request to run [task] now and again [interval] after each run,
  /// kept under [key], as the getters of [task] say.
  JobRequest.periodic({
    required this.task,
    required JobKey key,
    required Duration this.interval,
  }) : priority = task.priority,
       retry = task.retry,
       requires = task.requires.toSet().toList(),
       after = const [],
       unique = key,
       runAt = null;

  /// Throws a `JobsException` when this request cannot be kept as it is:
  /// of code `JobsErrorCode.invalidOptions` for a [retry] that cannot be
  /// followed or an [interval] that is not positive, and
  /// `unsupportedRequirement` for a requirement that [requirements] do not
  /// report on this system.
  void checkAgainst(JobRequirements requirements) {
    if (retry case final retry? when !retry.isValid) {
      throw JobsException(
        code: JobsErrorCode.invalidOptions,
        message:
            '$retry cannot be followed: give it at least one attempt and, '
            'with more, a positive first wait no longer than its max.',
      );
    }
    if (interval case final interval? when interval <= Duration.zero) {
      throw JobsException(
        code: JobsErrorCode.invalidOptions,
        message:
            'A periodic job runs again after a positive interval, not '
            '$interval.',
      );
    }
    for (final requirement in requires) {
      if (!requirements.supports(requirement)) {
        throw JobsException(
          code: JobsErrorCode.unsupportedRequirement,
          message:
              'This system does not report ${requirement.name}, so the job '
              'would never run: on the web, only JobRequirement.network is '
              'reported.',
        );
      }
    }
  }
}
