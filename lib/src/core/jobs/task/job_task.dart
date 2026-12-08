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

import 'package:fiber_services/src/core/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/core/jobs/options/retry_policy.dart';
import 'package:fiber_services/src/core/jobs/task/job_context.dart';
import 'package:fiber_services/src/core/jobs/task/job_outcome.dart';

/// The work of a job: its parameters, saved while the job waits, what it
/// does when it runs, and how the queue runs it.
///
/// Extend it for each kind of background work, mark the class `@Job`, and
/// enqueue it with `Jobs.enqueue`. A task holds plain values, never a
/// service or a callback, because it may run at the next launch: [run]
/// reads the services it needs when it runs.
///
/// How a job runs belongs to its task, so that every place that enqueues
/// an upload uploads it the same way. Override [priority], [requires],
/// [retry], [unique] and [timeout] when the defaults do not fit; they may
/// read the fields of the task:
///
/// ```dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask {
///   final PhotoId photoId;
///
///   const UploadPhoto(this.photoId);
///
///   @override
///   JobPriority get priority => JobPriority.high;
///
///   @override
///   List<JobRequirement> get requires => const [JobRequirement.network];
///
///   @override
///   JobKey get unique => JobKey('upload:$photoId');
///
///   @override
///   RetryPolicy get retry => const RetryPolicy.exponential(attempts: 10);
///
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     final response = await Services.photos.upload.send(photoId);
///     return switch (response.statusCode) {
///       200 => const JobOutcome.done(),
///       429 || 503 => JobOutcome.retry(response.retryAfter),
///       _ => const JobOutcome.fail('The server refused the photo.'),
///     };
///   }
/// }
///
/// await Jobs.enqueue(task: UploadPhoto(photo.id));
/// ```
abstract base class JobTask {
  /// A task.
  const JobTask();

  /// How urgent the job is: among the jobs ready to run, the most urgent
  /// starts first. [JobPriority.normal] by default.
  JobPriority get priority => JobPriority.normal;

  /// What the device must offer before an attempt starts, such as a
  /// network for an upload. None by default.
  ///
  /// Each requirement counts once, whatever its place or how many times it
  /// is listed:
  ///
  /// ```dart
  /// @override
  /// List<JobRequirement> get requires => const [
  ///   JobRequirement.unmeteredNetwork,
  ///   JobRequirement.charging,
  /// ];
  /// ```
  ///
  /// On the web only [JobRequirement.network] is reported: `Jobs.enqueue`
  /// refuses the others there.
  List<JobRequirement> get requires => const [];

  /// How many attempts the job gets and how long it waits between them,
  /// `null` for `JobsOptions.retry`.
  RetryPolicy? get retry => null;

  /// The key that keeps the job unique among the jobs still to run, `null`
  /// for none.
  ///
  /// While a queued or running job holds the key, `Jobs.enqueue` adds no
  /// second job and answers the id of the first one, so that tapping twice
  /// does not upload the same photo twice. Build it from the fields that
  /// make two tasks the same work, such as `JobKey('upload:$photoId')`. A
  /// periodic job ignores it: its key is its `@Job` name.
  JobKey? get unique => null;

  /// How long a run may take before it is cancelled and counts as failed,
  /// `null` for `JobsOptions.timeout`.
  Duration? get timeout => null;

  /// Does the work, and tells how it went.
  ///
  /// A task that throws is tried again as its `RetryPolicy` says, and the
  /// error is kept with the job. A long task checks `context.isCancelled`
  /// between its steps and stops early when it turns true.
  Future<JobOutcome> run(JobContext context);
}
