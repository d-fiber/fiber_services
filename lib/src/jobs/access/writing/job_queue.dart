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

import 'package:fiber_services/src/jobs/access/jobs.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';

/// The jobs of one `@Job` class [T], which a service of its file adds to
/// the queue: `jobs.<folders>.<job>`, written by the builder.
///
/// ```dart
/// final compress = await jobs.backup.compressBackup.add(CompressBackup(name));
/// await jobs.backup.uploadBackup.add(UploadBackup('$name.gz'), after: [compress]);
/// ```
///
/// A periodic task, which overrides `JobTask.every`, has a `PeriodicJob`
/// instead: the queue adds it alone.
final class JobQueue<T extends JobTask> {
  /// For generated code: the queue of [T], which the builder writes in the
  /// part of the file of [T].
  const JobQueue.internal();

  /// Adds [task] to the queue, and answers the id of its job.
  ///
  /// The job runs at [runAt] (now by default), once every job of [after] is
  /// done. Everything else comes from [task]: its requirements, its
  /// priority, its retry policy and its unique key. When a queued or
  /// running job already holds the key of `JobTask.unique`, the id of that
  /// job is answered and no second one is added.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.notInitialized` when
  /// the queue is not started, `invalidOptions` for a retry policy out of
  /// bounds or a periodic job in [after], `jobNotFound` for an unknown job
  /// in [after], `cycle` when the jobs would wait for each other,
  /// `unsupportedRequirement` for a requirement this platform cannot check,
  /// and `unavailable` when the job cannot be saved.
  Future<JobId> add({required T task, List<JobId> after = const [], DateTime? runAt}) =>
      Jobs.enqueue(task: task, after: after, runAt: runAt);
}
