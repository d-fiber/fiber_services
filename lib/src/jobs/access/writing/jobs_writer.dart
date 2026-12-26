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
import 'package:fiber_services/src/jobs/access/reading/job_group.dart';
import 'package:fiber_services/src/jobs/access/reading/jobs_observable.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/job/job_info.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';

/// The jobs of the app, as a service reads and changes them through its
/// `jobs` getter.
///
/// A service adds the jobs of its own file through the members the builder
/// writes for them, one per `@Job` class, under the folders of the file, as
/// for `Services`:
///
/// ```dart
/// // lib/src/backup/backup_service.dart
/// final compress = await jobs.backup.compressBackup.add(CompressBackup(name));
/// await jobs.backup.uploadBackup.add(UploadBackup('$name.gz'), after: [compress]);
/// ```
///
/// Any other job, whatever its file, is read, cancelled or retried by its
/// id here:
///
/// ```dart
/// Observable<int> get pending => jobs.pending.count;
/// Future<bool> cancelUpload(JobId id) => jobs.cancel(id);
/// ```
///
/// The members of a file are seen in that file alone, so a service never
/// adds the jobs of another one: it asks that service instead.
final class JobsWriter {
  /// The jobs, as `ServiceImpl.jobs` gives them.
  const JobsWriter();

  /// Cancels the job [id], and answers whether it was queued or running.
  ///
  /// A queued job is cancelled at once, with every job that waits for it.
  /// A running task sees `JobContext.isCancelled` turn true and should stop
  /// early; its job is cancelled once the task returns. A finished job
  /// stays as it is.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when no
  /// job has the id.
  Future<bool> cancel(JobId id) => Jobs.cancel(id);

  /// Runs the failed or cancelled job [id] again, as if it were just added,
  /// for example from a "Try again" button the screen hands to this
  /// service.
  ///
  /// The jobs that were cancelled because it failed stay cancelled: retry
  /// them too.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when no
  /// job has the id, `notRetryable` when it is not failed or cancelled, or
  /// waits for a job that is, and `keyInUse` when another queued or running
  /// job holds its key.
  Future<void> retry(JobId id) => Jobs.retry(id);

  /// Starts no new job until [resume]. The running ones go on, and jobs can
  /// still be added.
  void pause() => Jobs.pause();

  /// Starts the jobs again after [pause].
  void resume() => Jobs.resume();

  /// Whether the queue starts no new job, after [pause].
  bool get isPaused => Jobs.isPaused;

  /// The jobs waiting to run, in the order they would run.
  ///
  /// ```dart
  /// Observable<int> get pending => jobs.pending.count;
  /// ```
  JobGroup get pending => Jobs.pending;

  /// The jobs running now.
  JobGroup get running => Jobs.running;

  /// The jobs that are done, the latest first.
  JobGroup get done => Jobs.done;

  /// The jobs that failed for good, the latest first.
  JobGroup get failed => Jobs.failed;

  /// The jobs that were cancelled, the latest first.
  JobGroup get cancelled => Jobs.cancelled;

  /// The jobs in [state].
  JobGroup ofState(JobState state) => Jobs.ofState(state);

  /// The job [id], `null` when there is none.
  ///
  /// ```dart
  /// Observable<JobInfo?> upload(JobId id) => jobs.byId(id);
  /// ```
  JobsObservable<JobInfo?> byId(JobId id) => Jobs.byId(id);

  /// The job queued or running that holds [key], or else the last one added
  /// with it, `null` when none was.
  JobsObservable<JobInfo?> byKey(JobKey key) => Jobs.byKey(key);

  /// The attempts of the job [id], the first one first.
  JobsObservable<List<JobAttempt>> attempts(JobId id) => Jobs.attempts(id);
}
