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

import 'package:fiber_services/src/jobs/annotations/job_runner.dart';
import 'package:meta/meta_meta.dart';

/// Marks a `JobTask` class as a kind of job, saved under [name].
///
/// Every task you enqueue needs it: the queue must save the task and
/// rebuild it at the next launch. The class is a `final class` with a const
/// unnamed constructor whose parameters are its fields (`this.photoId`).
/// Each field is an `int`, `double`, `bool`, `String`, `DateTime`,
/// `Duration`, `Uint8List`, an enum, or an extension type over one of them,
/// nullable or not; any other type needs `@Convert(...)`.
///
/// ```dart
/// @Job('upload_photo')
/// final class UploadPhoto extends JobTask {
///   final PhotoId photoId;
///
///   const UploadPhoto(this.photoId);
///
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     await Services.photos.upload.send(photoId);
///     return const JobOutcome.done();
///   }
/// }
/// ```
///
/// [name] is what is saved: never change it once a version of the app
/// enqueued such a job. The class itself can be renamed freely.
///
/// A task that computes rather than waits is marked `@Job.background`, so
/// that the screens keep drawing while it runs:
///
/// ```dart
/// @Job.background('resize_photo')
/// final class ResizePhoto extends JobTask {
///   final String path;
///   final int width;
///
///   const ResizePhoto({required this.path, required this.width});
///
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     final resized = resize(File(path).readAsBytesSync(), width);
///     File('$path.small').writeAsBytesSync(resized);
///     return const JobOutcome.done();
///   }
/// }
/// ```
///
/// A task that repeats, like a sync every few hours, gives its interval
/// with `every:`. Nothing calls it: the queue schedules it at each start,
/// runs it at once the first time, then again [every] after each run ends.
/// Its class has a const unnamed constructor without parameters, since the
/// queue builds the task on its own:
///
/// ```dart
/// @Job('sync_tasks', every: Duration(hours: 6))
/// final class SyncTasks extends JobTask {
///   const SyncTasks();
///
///   @override
///   List<JobRequirement> get requires => const [JobRequirement.network];
///
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     await Services.tasks.sync();
///     return const JobOutcome.done();
///   }
/// }
/// ```
@Target({TargetKind.classType})
final class Job {
  /// The name saved with the jobs of this class.
  final String name;

  /// Where the jobs of this class run.
  final JobRunner runner;

  /// How long after each run the job runs again, `null` for a task that
  /// is enqueued by hand and runs once.
  ///
  /// A periodic job is kept under its [name] as its key. Changing [every]
  /// keeps the job and its next run, and takes the new interval at the
  /// next start; removing it cancels the job at the next start. A periodic
  /// job never ends, even after a failure: its last error stays in
  /// `JobInfo.error`, and it runs again at its next interval.
  final Duration? every;

  /// A kind of job saved under [name], run next to the screens, run again
  /// [every] that long when given.
  ///
  /// [name] is made of lowercase letters, digits and underscores, starts
  /// with a letter, and is unique in the app. [every] is positive.
  const Job(this.name, {this.every}) : runner = JobRunner.main;

  /// A kind of job saved under [name], run in the background, for a task
  /// that keeps the processor busy (resizing an image, hashing a file).
  ///
  /// The task can use its fields, its `JobContext`, files and plugins, but
  /// not the services of the app: the generator refuses a class that names
  /// a widget, `Services`, `Jobs`, `Logan` or `Analytika`. On the web, the
  /// task runs next to the screens. [every] makes it periodic, as for
  /// [Job.new].
  const Job.background(this.name, {this.every}) : runner = JobRunner.background;
}
