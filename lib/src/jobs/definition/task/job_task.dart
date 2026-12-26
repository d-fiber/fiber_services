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

import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_services/src/device/daemon.dart';
import 'package:fiber_services/src/events/events_writer.dart';
import 'package:fiber_services/src/jobs/definition/options/retry_policy.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/definition/task/job_outcome.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services_analytika/fiber_services_analytika.dart';

/// The work of a job: its parameters, saved while the job waits, what it
/// does when it runs, and how the queue runs it.
///
/// Extend it for each kind of background work, in the file of the service
/// that adds it, mark the class `@Job`, and add it from that service with
/// `jobs.<folders>.<task>.add`. A task holds plain values, never a
/// service or a callback, because it may run at the next launch: [run]
/// reads the services it needs when it runs.
///
/// How a job runs belongs to its task, so that every place that enqueues
/// an upload uploads it the same way. Override [priority], [requires],
/// [retry], [unique], [timeout] and [every] when the defaults do not fit;
/// they may read the fields of the task:
///
/// ```dart
/// @Job(name: 'upload_photo')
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
/// // In PhotosServiceImpl, in lib/src/photos/photos_service.dart:
/// await jobs.photos.uploadPhoto.add(UploadPhoto(photo.id));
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

  /// How long after each run the job runs again, `null` for a task that
  /// is enqueued by hand and runs once.
  ///
  /// A task that repeats, like a sync every few hours, overrides it.
  /// Nothing enqueues it: the queue schedules it at each start, runs it at
  /// once the first time, then again [every] after each run ends. Its class
  /// has a const unnamed constructor without parameters, since the queue
  /// builds the task on its own:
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
  ///   List<JobRequirement> get requires => const [JobRequirement.network];
  ///
  ///   @override
  ///   Future<JobOutcome> run(JobContext context) async {
  ///     await context.service<BackupService>().upload();
  ///     return const JobOutcome.done();
  ///   }
  /// }
  /// ```
  ///
  /// A periodic job is kept under its `@Job` name as its key, and ignores
  /// [unique]. Changing [every] keeps the job and its next run, and takes
  /// the new interval at the next start; removing the override cancels the
  /// job at the next start. A periodic job never ends, even after a
  /// failure: its last error stays in `JobInfo.error`, and it runs again at
  /// its next interval. An interval that is not positive stops
  /// `Jobs.initialize` with a `JobsException` of code
  /// `JobsErrorCode.invalidOptions`.
  ///
  /// A service does not add such a task: its member under `jobs` is a
  /// `PeriodicJob`, which only reads the job. `Jobs.enqueue` of such a
  /// task, as in a test, adds a job that runs once, next to the periodic
  /// one: [every] counts only for the job the queue schedules on its own.
  Duration? get every => null;

  /// Writes to the logs of the app from this task:
  ///
  /// ```dart
  /// @override
  /// Future<JobOutcome> run(JobContext context) async {
  ///   log.info(message: 'Backup started.', tag: AppTags.backup);
  ///   await context.service<BackupService>().backUp();
  ///   return const JobOutcome.done();
  /// }
  /// ```
  ///
  /// The queue already logs each attempt under `Jobs.logTag`, without the
  /// fields of the task: write here what only the task knows. A task with
  /// `isBackground: true` cannot use it, and the build refuses it: it gives
  /// what it would log in its answer instead.
  LogWriter get log => const LogWriter();

  /// Records to the analytics of the app what only this task knows: its
  /// events of the `@Analytics` group of its file, the errors it shows and
  /// its retries.
  ///
  /// ```dart
  /// @override
  /// Future<JobOutcome> run(JobContext context) async {
  ///   final report = await context.service<BackupService>().backUp();
  ///   analytika.backup.uploaded(files: report.files);
  ///   return const JobOutcome.done();
  /// }
  /// ```
  ///
  /// Nothing is recorded while no service called `Analytika.initialize()`.
  /// A task with `isBackground: true` cannot use it, and the build refuses
  /// it.
  AnalytikaWriter get analytika => const AnalytikaWriter();

  /// The device this app runs on: network, battery, memory, storage and
  /// the other parts of [Daemon].
  ///
  /// Each part is an `Observable`: `value` is the last state known, `stream`
  /// follows each change, and `read()` asks the device now. A task reads
  /// it to adapt its work, while [requires] waits for a state before the
  /// attempt starts:
  ///
  /// ```dart
  /// @override
  /// Future<JobOutcome> run(JobContext context) async {
  ///   final network = await daemon.network.read();
  ///   final quality = network?.isMetered == true ? Quality.low : Quality.high;
  ///   await context.service<PhotoService>().upload(photoId, quality: quality);
  ///   return const JobOutcome.done();
  /// }
  /// ```
  ///
  /// A test sets what the device reports with
  /// `Daemon.instance.debugOverride`, which this getter reads. A task with
  /// `isBackground: true` cannot use it, and the build refuses it: the
  /// device answers the main isolate only.
  Daemon get daemon => Daemon.instance;

  /// Sends the events of the file of this task, as its service does:
  ///
  /// ```dart
  /// @override
  /// Future<JobOutcome> run(JobContext context) async {
  ///   final report = await context.service<BackupService>().backUp();
  ///   events.backup.backupUploaded.send(BackupUploaded(files: report.files));
  ///   return const JobOutcome.done();
  /// }
  /// ```
  ///
  /// A task listens to no event: its service does, from its `initialize()`. A
  /// task with `isBackground: true` cannot use it, and the build refuses
  /// it.
  EventsWriter get events => const EventsWriter();

  /// Does the work, and tells how it went.
  ///
  /// A task that throws is tried again as its `RetryPolicy` says, and the
  /// error is kept with the job. A long task checks `context.isCancelled`
  /// between its steps and stops early when it turns true.
  Future<JobOutcome> run(JobContext context);
}
