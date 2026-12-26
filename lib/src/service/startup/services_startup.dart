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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_log/testing.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/device/adapters/daemon_analytika_device.dart';
import 'package:fiber_services/src/device/adapters/daemon_log_device.dart';
import 'package:fiber_services/src/device/daemon.dart';
import 'package:fiber_services/src/diagnostics/device_snapshot_feed.dart';
import 'package:fiber_services/src/diagnostics/native_crash_bridge.dart';
import 'package:fiber_services/src/jobs/access/jobs.dart';
import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_diagnostics.dart';
import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/permissions.dart';
import 'package:fiber_services/src/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/preferences/preferences.dart';
import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
import 'package:fiber_services/src/service/scope/release_all.dart';
import 'package:fiber_services/src/service/startup/bridges/analytika_breadcrumbs_provider.dart';
import 'package:fiber_services/src/service/startup/bridges/daemon_job_requirements.dart';
import 'package:fiber_services/src/service/startup/startup_plan.dart';
import 'package:fiber_services_analytika/fiber_services_analytika.dart';
import 'package:fiber_services_blackbox/fiber_services_blackbox.dart';
import 'package:fiber_services_chrono/fiber_services_chrono.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// What the generated `FiberServices` runs: the start of the database,
/// `Logan`, the preferences, the jobs and the services, and, for a test, their
/// reset in the reverse order, `Analytika` included when a service started
/// it.
@internal
// The app starts once, from the generated code, so its members are static.
// ignore: avoid_classes_with_only_static_members
abstract final class ServicesStartup {
  /// The [initialize] running or completed, `null` before it and once
  /// [reset] started.
  static Future<void>? _initializing;

  /// The [reset] running, `null` when none is.
  static Future<void>? _resetting;

  /// The member the start of the services is timed as, the root of the
  /// calls it makes.
  static const ChronoMember _servicesStart = ChronoMember(service: 'Services', method: 'initialize');

  /// The native side of the crashes.
  static final NativeCrashBridge _nativeCrashes = NativeCrashBridge();

  /// What keeps the device context of the timings and the crashes.
  static final DeviceSnapshotFeed _snapshots = DeviceSnapshotFeed(daemon: Daemon.instance, native: _nativeCrashes);

  /// What [isInitialized] shows.
  static final ObservableBoolean _isInitialized = ObservableBoolean();

  /// Whether [initialize] completed and [reset] was not called since, now
  /// and as it changes; a failed [initialize] leaves it `false`.
  static final Observable<bool> isInitialized = _isInitialized.observable();

  /// Opens the database, starts `Logan` and the preferences, gives
  /// `Analytika` its device, starts the jobs of [jobRegistry] paused, their
  /// tasks reading their service through [jobServices] and run by the
  /// system through `fiberBackgroundJobs` of [backgroundJobsLibrary], runs
  /// [createServices] once the statuses of [permissions] are read, then
  /// resumes the jobs.
  ///
  /// `Analytika` is not started here: the line `Analytika.initialize()` of
  /// a service of the app starts it, with the device set here, so that
  /// removing that line turns the analytics off.
  ///
  /// Logan, `Analytika` and the jobs read the device through interfaces of
  /// their own; this is where they get `Daemon`, which no other package
  /// reaches.
  ///
  /// The jobs are paused so that a service can enqueue some in its `init()`
  /// without one running before every service is created.
  ///
  /// Calling it again while it runs or once it ran gives the future of the
  /// first call. Called while a [reset] runs, it starts once that [reset]
  /// completed. When it throws, what it started is stopped, the services
  /// are forgotten with [resetServices], and a later call tries again.
  static Future<void> initialize({
    required CreateServices createServices,
    required ResetServices resetServices,
    required LogOptions log,
    required JobsOptions jobs,
    required JobRegistry jobRegistry,
    ChronoOptions chrono = const ChronoOptions(),
    BlackboxOptions blackbox = const BlackboxOptions(),
    required CommonDatabase? database,
    required DatabaseKeyStore keys,
    required LogDeviceSource? logDevice,
    required AnalytikaDeviceSource? analytikaDevice,
    required PreferencesStorage? preferences,
    JobServiceLookup? jobServices,
    String? backgroundJobsLibrary,
    List<PermissionKind> permissions = const <PermissionKind>[],
  }) {
    if (_initializing case final running?) return running;
    final plan = StartupPlan(
      createServices: createServices,
      log: log,
      jobs: jobs,
      chrono: chrono,
      blackbox: blackbox,
      jobRegistry: jobRegistry,
      database: database,
      keys: keys,
      logDevice: logDevice,
      analytikaDevice: analytikaDevice,
      preferences: preferences,
      jobServices: jobServices,
      backgroundJobsLibrary: backgroundJobsLibrary,
      permissions: permissions,
    );
    late final Future<void> started;
    started = _startAfterReset(plan).catchError((Object error, StackTrace stackTrace) async {
      if (identical(_initializing, started)) {
        _initializing = null;
      }
      try {
        await _stop(resetServices);
      } on Object {
        // The error of the start explains more than one of the release.
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
    return _initializing = started;
  }

  /// Puts everything [initialize] started back as before it, for a test:
  /// stops the jobs, forgets the services with [resetServices], stops the
  /// preferences, `Analytika` and `Logan`, then forgets what the device
  /// reported and closes the database, with every lease a service still
  /// holds.
  ///
  /// The services are forgotten, never released: a service lives as long
  /// as the app, so a timer or a socket it opened stays open, and a test
  /// replaces such a service with a fake.
  ///
  /// Each step runs even when one before it throws, and the first error is
  /// thrown once they all ran. Does nothing before [initialize]. Calling it
  /// again while it runs gives the future of the first call. It waits for
  /// an [initialize] still running, and does not wait for one that
  /// completed, so that it also completes in the fake time of another
  /// widget test.
  static Future<void> reset(ResetServices resetServices) {
    final initializing = _initializing;
    if (initializing == null) return _resetting ?? Future<void>.value();
    _initializing = null;
    late final Future<void> resetting;
    resetting = _resetAfter(initializing: initializing, resetServices: resetServices).whenComplete(() {
      if (identical(_resetting, resetting)) {
        _resetting = null;
      }
    });
    return _resetting = resetting;
  }

  /// Waits for a [reset] still running, then starts what [plan] asks.
  static Future<void> _startAfterReset(StartupPlan plan) async {
    if (_resetting case final resetting?) {
      await resetting.then<void>((_) {}, onError: (Object _) {});
    }
    await _start(plan);
  }

  /// Starts what [plan] asks, each step once the ones it needs are ready.
  static Future<void> _start(StartupPlan plan) async {
    WidgetsFlutterBinding.ensureInitialized();
    // ignore: invalid_use_of_visible_for_testing_member
    await Database.initialize(database: plan.database, keys: plan.keys);
    await Future.wait([
      _startLog(plan),
      // ignore: invalid_use_of_visible_for_testing_member
      Preferences.initialize(storage: plan.preferences, keys: plan.keys),
    ]);
    // ignore: invalid_use_of_internal_member
    Analytika.defaultDevice = plan.analytikaDevice ?? const DaemonAnalytikaDevice();
    Logan.contextProviders.add(const AnalytikaBreadcrumbsProvider());
    Preferences.store.issues.forEach(_report);
    await _startDiagnostics(plan);
    // ignore: invalid_use_of_internal_member
    await Jobs.initializePaused(
      registry: plan.jobRegistry,
      options: plan.jobs,
      requirements: const DaemonJobRequirements.platform(),
      services: plan.jobServices,
      backgroundLibrary: plan.database == null ? plan.backgroundJobsLibrary : null,
      diagnostics: WakeDiagnostics(log: plan.log, chrono: plan.chrono, blackbox: plan.blackbox),
    );
    await Permissions.instance.start(plan.permissions);
    await Chrono.instance.timeRoot(
      member: _servicesStart,
      origin: CallOrigin.startup,
      call: () async => plan.createServices(),
    );
    Jobs.resume();
    _isInitialized.set(true);
  }

  /// Starts the capture of the crashes, writes those the native side wrote
  /// as the last launch died, starts the timings of the service calls, and,
  /// out of a test, follows the device for the context of both.
  static Future<void> _startDiagnostics(StartupPlan plan) async {
    await Blackbox.instance.initialize(options: plan.blackbox, database: plan.database, keys: plan.keys);
    if (await _nativeCrashes.takePending() case final pending?) {
      Blackbox.instance.ingest(pending);
    }
    await Chrono.instance.initialize(options: plan.chrono, database: plan.database, keys: plan.keys);
    if (plan.logDevice == null) {
      await _snapshots.start();
    }
  }

  /// Starts `Logan` with the options of [plan], on the device a test
  /// describes when it gives one, and on the device read through `daemon`
  /// otherwise.
  static Future<void> _startLog(StartupPlan plan) {
    if (plan.logDevice case final device?) {
      // ignore: invalid_use_of_visible_for_testing_member
      return startLogForTest(options: plan.log, device: device);
    }
    return Logan.initialize(
      device: const DaemonLogDevice(),
      keepFor: plan.log.keepFor,
      isPrintingToConsole: plan.log.isPrintingToConsole,
    );
  }

  /// Writes [issue] to the logs; it names keys of preferences, never their
  /// values.
  static void _report(PreferenceEncryptionIssue issue) =>
      Logan.warning(message: issue.message, data: {'issue': issue.name});

  /// Waits for [initializing] when it has not completed, then stops what
  /// it started, forgets the services with [resetServices], the device and
  /// the database; when it failed, it stopped what it started itself, and
  /// only the device and the database are left to forget.
  static Future<void> _resetAfter({required Future<void> initializing, required ResetServices resetServices}) async {
    if (!_isInitialized.value) {
      try {
        await initializing;
      } on Object {
        return releaseAll([_forgetDevice, _forgetDatabase]);
      }
    }
    return releaseAll([() => _stop(resetServices), _forgetDevice, _forgetDatabase]);
  }

  /// Stops the jobs, forgets the services with [resetServices], then stops
  /// the preferences, `Analytika` when a service started it, and `Logan`,
  /// each one even when one before it throws.
  static Future<void> _stop(ResetServices resetServices) {
    _isInitialized.set(false);
    Logan.contextProviders.remove(const AnalytikaBreadcrumbsProvider());
    return releaseAll([
      Jobs.dispose,
      resetServices,
      Chrono.instance.dispose,
      _snapshots.stop,
      Blackbox.instance.dispose,
      Preferences.dispose,
      Analytika.dispose,
      _forgetAnalytikaDevice,
      Logan.dispose,
    ]);
  }

  /// Forgets the overrides and the values of the device, so that what a
  /// service of a test follows reads nothing of the next test.
  static Future<void> _forgetDevice() async {
    // ignore: invalid_use_of_visible_for_testing_member
    Daemon.instance.debugReset();
  }

  /// Closes the database with the leases the services still hold, so that
  /// the next test opens its own.
  static Future<void> _forgetDatabase() async {
    // ignore: invalid_use_of_visible_for_testing_member
    Database.reset();
  }

  /// Gives `Analytika` back the device that reports nothing, so that a
  /// test that started the services leaves no device to the next one.
  static Future<void> _forgetAnalytikaDevice() async {
    // ignore: invalid_use_of_internal_member
    Analytika.defaultDevice = const AnalytikaDeviceSource.none();
  }
}
