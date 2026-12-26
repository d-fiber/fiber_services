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
import 'package:fiber_services/src/jobs/access/reading/jobs_observable.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/job/job_info.dart';

/// The periodic job of the `@Job` class [T], which overrides
/// `JobTask.every`: the queue adds it alone at start, so a service only
/// reads it, through `jobs.<folders>.<job>`.
///
/// ```dart
/// Observable<JobInfo?> get dailyBackup => jobs.backup.dailyBackup.info;
/// ```
final class PeriodicJob<T extends JobTask> {
  /// The key the queue keeps the job under: the name of its `@Job`.
  final JobKey key;

  /// For generated code: the periodic job of [T], which the builder writes
  /// in the part of the file of [T].
  const PeriodicJob.internal(this.key);

  /// The job, queued or running, or else its last run, `null` before the
  /// queue first added it.
  JobsObservable<JobInfo?> get info => Jobs.byKey(key);
}
