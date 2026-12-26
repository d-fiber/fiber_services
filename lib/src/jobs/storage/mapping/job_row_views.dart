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

import 'package:fiber_services/src/jobs/definition/options/retry_policy.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/job/job_info.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:fiber_services/src/jobs/support/log/job_log.dart';
import 'package:meta/meta.dart';

/// A row of the table of the jobs as the rest of the queue reads it: the
/// model the reads give, the retry policy it was enqueued with, and the
/// log of its job.
@internal
extension JobRowViewsExtension on JobRow {
  /// This row as the job the reads give.
  JobInfo get info => JobInfo(
    id: id,
    name: name,
    state: state,
    priority: priority,
    attempts: attempts,
    maxAttempts: maxAttempts,
    nextRunAt: nextRunAt,
    requirements: requirements,
    createdAt: createdAt,
    updatedAt: updatedAt,
    key: key,
    interval: interval,
    error: switch (errorKind) {
      null => null,
      final kind => JobError(kind: kind, type: errorType, message: errorMessage),
    },
    progress: progress,
    finishedAt: finishedAt,
  );

  /// The retry policy the job was enqueued with, from the columns that
  /// keep it.
  RetryPolicy get retryPolicy => RetryPolicy.exponential(first: retryFirst, max: retryMax, attempts: maxAttempts);

  /// The log of the job.
  JobLog get log => JobLog(name: name, id: id);

  /// The key of the run of the job: the one saved at enqueue, or one made
  /// of its id and creation time for a job saved before keys existed,
  /// which stays the same for every attempt too.
  String get idempotencyKeyOrDefault =>
      idempotencyKey.isNotEmpty ? idempotencyKey : 'job-${id.value}-${createdAt.microsecondsSinceEpoch}';
}
