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

import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/jobs/access/reading/job_group.dart';
import 'package:fiber_services/src/jobs/access/reading/jobs_observable.dart';
import 'package:fiber_services/src/jobs/access/reading/same_list.dart';
import 'package:fiber_services/src/jobs/background/platform_wakes.dart'
    if (dart.library.js_interop) 'package:fiber_services/src/jobs/background/platform_wakes_web.dart';
import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/job_request.dart';
import 'package:fiber_services/src/jobs/execution/engine/current_engine.dart';
import 'package:fiber_services/src/jobs/execution/engine/job_engine.dart';
import 'package:fiber_services/src/jobs/execution/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/job/job_info.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/scheduling/jobs_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_diagnostics.dart';
import 'package:fiber_services/src/jobs/storage/mapping/attempt_row_views.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:fiber_services/src/jobs/support/log/job_log.dart';
import 'package:flutter/foundation.dart';

/// The queue of the jobs of the app: work that is saved until it is done,
/// tried again after a failure, and picked up again at the next launch.
///
/// Use it for work that cannot always be done at the moment the user asks
/// for it: a photo to upload while the phone is offline, a message to send
/// when the server is down, a sync that waits for a network. Done in a
/// service, that work is lost when the app is killed, and each service
/// writes its own retries. A job survives a restart and retries on its own.
///
/// A service adds the jobs of its file and changes any job through its
/// `jobs` getter, never through this class:
///
/// ```dart
/// final id = await jobs.photos.uploadPhoto.add(UploadPhoto(photo.id));
/// ```
///
/// A screen only reads the jobs here, and asks a service to change them:
///
/// ```dart
/// Jobs.byId(id).stream.listen(showUpload);
/// Jobs.pending.count.stream.listen(showBadge);
/// ```
///
/// The task says how it runs: its priority, its requirements, its retry
/// policy and its unique key are getters of `JobTask`. A job runs once its
/// time came (`runAt`), the jobs it waits for (`after`) are done and its
/// requirements are met, the most urgent first. A task that throws or
/// answers `JobOutcome.retry()` is tried again later, as its `RetryPolicy`
/// says; a job that fails for good cancels the jobs that wait for it. A
/// task that overrides `JobTask.every` is periodic: the queue schedules it
/// at each start, without any call. Each attempt is logged to `Logan` under [logTag], without the
/// parameters of the task.
///
/// `FiberServices.initialize()` starts the queue for you. An app without it
/// calls [initialize] with `FiberServices.jobRegistry`, the registry
/// generated in `lib/gen/services.g.dart`, and the [JobRequirements] of its
/// device.
///
/// Jobs run only while the app runs: a job due while the app is closed runs
/// at the next launch.
// The app has one queue, used from anywhere, so its members are static.
// ignore: avoid_classes_with_only_static_members
abstract final class Jobs {
  static Future<void>? _initializing;
  static Future<void>? _disposing;
  static int _generation = 0;

  /// The tag of the log entries of the queue.
  ///
  /// ```dart
  /// Logan.logs.tagged(Jobs.logTag);
  /// ```
  static const LogTag logTag = JobLog.tag;

  /// Starts the queue with the jobs of [registry], run as [options] says,
  /// their requirements read from [requirements].
  ///
  /// ```dart
  /// await Jobs.initialize(
  ///   registry: FiberServices.jobRegistry,
  ///   requirements: const JobRequirements.none(),
  /// );
  /// ```
  ///
  /// The jobs the last launch left unfinished run again, and the finished
  /// jobs older than `JobsOptions.keepFinishedFor` are forgotten. Each
  /// periodic kind of [registry] is scheduled under its name: a job that
  /// already holds that name keeps its next run and takes the interval,
  /// priority, requirements and retry policy of now. A periodic job whose
  /// kind is no longer periodic, or no longer exists, is cancelled. Calling
  /// it again while started does nothing more.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.invalidOptions` for
  /// options out of their bounds, a periodic task whose `every` is not
  /// positive or whose retry policy cannot be followed, `unsupportedRequirement` for a periodic task that
  /// requires what this platform cannot check, `unknownJob` when two jobs
  /// of [registry] share a name, and `unavailable` when the storage cannot
  /// be opened. A later call tries again.
  ///
  /// A test uses `startJobsForTest` of `package:fiber_services/testing.dart` instead.
  static Future<void> initialize({
    required JobRegistry registry,
    required JobRequirements requirements,
    JobsOptions options = const JobsOptions(),
  }) => initializeWith(
    registry: registry,
    options: options,
    environment: JobsEnvironment.device(requirements: requirements),
  );

  /// [initialize] in [environment], paused when [isPaused].
  @internal
  ///
  /// With [backgroundLibrary], the library of the generated
  /// `fiberBackgroundJobs`, the system runs the background jobs while the
  /// app is in the background or closed, where the platform allows it.
  static Future<void> initializeWith({
    required JobRegistry registry,
    required JobsOptions options,
    required JobsEnvironment environment,
    bool isPaused = false,
    String? backgroundLibrary,
    WakeDiagnostics diagnostics = const WakeDiagnostics(),
  }) => _initializing ??= _startAfterDispose(
    registry: registry,
    options: options,
    environment: environment,
    isPaused: isPaused,
    backgroundLibrary: backgroundLibrary,
    diagnostics: diagnostics,
  );

  /// The name of the function the builder writes in `lib/gen/services.g.dart`
  /// for the system to run the background jobs.
  @internal
  static const String backgroundEntryName = 'fiberBackgroundJobs';

  /// [initialize], paused until [resume].
  ///
  /// `FiberServices.initialize()` uses it so that services can enqueue jobs
  /// in their `init()` while no task runs before every service exists.
  @internal
  static Future<void> initializePaused({
    required JobRegistry registry,
    required JobsOptions options,
    required JobRequirements requirements,
    JobServiceLookup? services,
    String? backgroundLibrary,
    WakeDiagnostics diagnostics = const WakeDiagnostics(),
  }) => initializeWith(
    registry: registry,
    options: options,
    environment: JobsEnvironment.device(
      requirements: requirements,
      services: services,
      wakes: backgroundLibrary == null ? null : platformWakeScheduler(),
    ),
    isPaused: true,
    backgroundLibrary: backgroundLibrary,
    diagnostics: diagnostics,
  );

  /// Whether the queue is started, now and as it changes.
  ///
  /// A screen that shows the jobs waits for it rather than reading them too
  /// early:
  ///
  /// ```dart
  /// Jobs.isInitialized.value;               // false
  /// await Jobs.initialize(
  ///   registry: FiberServices.jobRegistry,
  ///   requirements: const JobRequirements.none(),
  /// );
  /// Jobs.isInitialized.value;               // true
  /// Jobs.isInitialized.stream.listen(show); // true, then false
  /// await Jobs.dispose();
  /// ```
  static Observable<bool> get isInitialized => CurrentEngine.isSet;

  /// Whether the queue starts no new attempt, after [pause].
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.notInitialized`
  /// before [initialize].
  static bool get isPaused => CurrentEngine.require().isPaused;

  /// Adds [task] to the queue, and answers the id of its job.
  ///
  /// The job runs at [runAt] (now by default), once every job of [after] is
  /// done. A job listed twice in [after] counts once. Everything else comes
  /// from [task]: it starts once the requirements of `JobTask.requires` are
  /// met, before the jobs of a lower `JobTask.priority`, and a failure is
  /// retried as `JobTask.retry` says, or as `JobsOptions.retry` says when it
  /// is `null`.
  ///
  /// A service adds its jobs through `jobs` instead, which calls this
  /// one; a test may call it directly:
  ///
  /// ```dart
  /// final upload = await Jobs.enqueue(task: UploadPhoto(photo.id));
  /// await Jobs.enqueue(task: NotifyFriends(photo.id), after: [upload]);
  /// ```
  ///
  /// When a queued or running job already holds the key of
  /// `JobTask.unique`, no second job is added and the id of the existing
  /// one is answered, so that tapping twice does not upload the same photo
  /// twice. A key is free again once its job ended. A job that waits for a
  /// job that already failed or was cancelled is cancelled at once.
  ///
  /// Called before [initialize] completes, it waits for it. Throws a
  /// `JobsException` of code `JobsErrorCode.notInitialized` when the queue
  /// is not started, `unknownJob` for a task without `@Job`,
  /// `invalidOptions` for a retry policy out of bounds or a periodic job in
  /// [after], `jobNotFound` for an unknown job in [after], `cycle` when the
  /// jobs would wait for each other, `unsupportedRequirement` for a
  /// requirement this platform cannot check, and `unavailable` when the job
  /// cannot be saved.
  static Future<JobId> enqueue({required JobTask task, List<JobId> after = const [], DateTime? runAt}) => _write(
    action: 'be written',
    write: (engine) => engine.enqueue(JobRequest.once(task: task, after: after, runAt: runAt)),
  );

  /// Cancels the job [id], and answers whether it was queued or running.
  ///
  /// A queued job is cancelled at once, with every job that waits for it.
  /// A running task sees `JobContext.isCancelled` turn true and should stop
  /// early; its job is cancelled once the task returns. A finished job
  /// stays as it is.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when no
  /// job has the id, and what [enqueue] throws without the queue.
  static Future<bool> cancel(JobId id) => _write(action: 'be cancelled', write: (engine) => engine.cancel(id));

  /// Runs the failed or cancelled job [id] again, as if it were just
  /// enqueued, for example from a "Try again" button.
  ///
  /// The jobs that were cancelled because it failed stay cancelled: retry
  /// them too.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when no
  /// job has the id, `notRetryable` when it is not failed or cancelled, or
  /// waits for a job that is, and `keyInUse` when another queued or running
  /// job holds its key.
  static Future<void> retry(JobId id) => _write(action: 'be retried', write: (engine) => engine.retry(id));

  /// Starts no new job until [resume]. The running ones go on, and jobs can
  /// still be enqueued.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.notInitialized`
  /// before [initialize].
  static void pause() => CurrentEngine.require().pause();

  /// Starts the jobs again after [pause].
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.notInitialized`
  /// before [initialize].
  static void resume() => CurrentEngine.require().resume();

  /// The jobs waiting to run, in the order they would run.
  ///
  /// ```dart
  /// Jobs.pending.count.stream.listen(showBadge);
  /// ```
  static JobGroup get pending => JobGroup.internal(JobState.queued);

  /// The jobs running now.
  static JobGroup get running => JobGroup.internal(JobState.running);

  /// The jobs that are done, the latest first, kept for
  /// `JobsOptions.keepFinishedFor`.
  static JobGroup get done => JobGroup.internal(JobState.done);

  /// The jobs that failed for good, the latest first, kept for
  /// `JobsOptions.keepFinishedFor`.
  static JobGroup get failed => JobGroup.internal(JobState.failed);

  /// The jobs that were cancelled, the latest first, kept for
  /// `JobsOptions.keepFinishedFor`.
  static JobGroup get cancelled => JobGroup.internal(JobState.cancelled);

  /// The jobs in [state].
  static JobGroup ofState(JobState state) => JobGroup.internal(state);

  /// The job [id], `null` when there is none.
  ///
  /// ```dart
  /// Jobs.byId(id).stream.listen(showUpload);
  /// ```
  static JobsObservable<JobInfo?> byId(JobId id) =>
      JobsObservable.internal(read: (store) => store.dao.reads.find(id)?.info);

  /// The job queued or running that holds [key], or else the last one
  /// enqueued with it, `null` when none was.
  static JobsObservable<JobInfo?> byKey(JobKey key) => JobsObservable.internal(
    read: (store) => (store.dao.reads.activeWithKey(key) ?? store.dao.reads.latestWithKey(key))?.info,
  );

  /// The attempts of the job [id], the first one first, kept for
  /// `JobsOptions.keepFinishedFor`.
  static JobsObservable<List<JobAttempt>> attempts(JobId id) => JobsObservable.internal(
    read: (store) => [for (final row in store.dao.reads.attemptsOf(id)) row.info],
    same: sameList(),
  );

  /// Completes once no job runs and no job is ready to start.
  @visibleForTesting
  static Future<void> get idle => CurrentEngine.value?.settle() ?? Future<void>.value();

  /// The requirements the queue watches now, those a queued job needs, in
  /// the order of `JobRequirement.values`.
  @visibleForTesting
  static List<JobRequirement> get followedRequirements => CurrentEngine.require().followedRequirements;

  /// Whether the queue waits for a job due later.
  @visibleForTesting
  static bool get isWakeTimerOn => CurrentEngine.value?.isWakeTimerOn ?? false;

  /// Stops the queue: no job starts anymore and the streams of its reads
  /// close. Does nothing before [initialize], and never throws.
  ///
  /// A running task sees `JobContext.isCancelled` turn true, and its job
  /// runs again at the next [initialize], without counting as a failure.
  static Future<void> dispose() {
    final initializing = _initializing;
    if (initializing == null) return _disposing ?? Future<void>.value();
    _initializing = null;
    _generation++;
    return _disposing = _dispose(initializing);
  }

  static Future<void> _dispose(Future<void> initializing) async {
    final generation = _generation;
    try {
      if (CurrentEngine.value == null) {
        await initializing.catchError((Object _) {});
      }
      final engine = CurrentEngine.value;
      CurrentEngine.value = null;
      if (engine == null) return;
      await engine.dispose();
      engine.store.dao.close();
    } on Object catch (failure, stackTrace) {
      JobLog.unavailable(action: 'be released', failure: failure, stackTrace: stackTrace);
    } finally {
      if (generation == _generation) {
        _disposing = null;
      }
    }
  }

  /// Starts the engine once the last [dispose] completed. A failed start
  /// leaves the queue stopped so that a later [initialize] tries again.
  /// Tells the system side how to run the background jobs, and gives what
  /// the app misses for it, `null` when nothing is missing or the system
  /// side cannot be reached, which is logged.
  static Future<JobsException?> _connectWakes(
    JobsWakeScheduler wakes, {
    required String library,
    required WakeDiagnostics diagnostics,
  }) async {
    try {
      final problem = await wakes.connect(library: library, name: backgroundEntryName, diagnostics: diagnostics);
      if (problem == null) return null;
      return JobsException(code: JobsErrorCode.backgroundNotConfigured, message: problem);
    } on Object catch (failure, stackTrace) {
      JobLog.unavailable(action: 'connect to the wakes of the system', failure: failure, stackTrace: stackTrace);
      return null;
    }
  }

  static Future<void> _startAfterDispose({
    required JobRegistry registry,
    required JobsOptions options,
    required JobsEnvironment environment,
    required bool isPaused,
    required String? backgroundLibrary,
    required WakeDiagnostics diagnostics,
  }) async {
    final generation = _generation;
    await _disposing;
    try {
      final engine = CurrentEngine.value = await JobEngine.open(
        registry: registry,
        options: options,
        environment: environment,
        isPaused: isPaused,
      );
      if (backgroundLibrary != null && registry.types.any((type) => type.isBackground)) {
        final problem = await _connectWakes(environment.wakes, library: backgroundLibrary, diagnostics: diagnostics);
        if (problem != null && kDebugMode) {
          CurrentEngine.value = null;
          await engine.dispose();
          engine.store.dao.close();
          throw problem;
        }
        if (problem != null) {
          JobLog.unavailable(
            action: 'run the background jobs with the app closed',
            failure: problem,
            stackTrace: StackTrace.current,
          );
        }
      }
    } on Object {
      if (generation == _generation) {
        _initializing = null;
      }
      rethrow;
    }
  }

  /// Runs [write] on the engine, waiting for [initialize] when it runs.
  static Future<T> _write<T>({required T Function(JobEngine engine) write, required String action}) async {
    final engine = CurrentEngine.value ?? await _waitForEngine();
    try {
      return write(engine);
    } on Object catch (failure, stackTrace) {
      throw JobsException.of(failure: failure, stackTrace: stackTrace, action: action);
    }
  }

  static Future<JobEngine> _waitForEngine() async {
    final initializing = _initializing;
    if (initializing != null) {
      await initializing;
    }
    return CurrentEngine.require();
  }
}
