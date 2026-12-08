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

import 'package:fiber_analytika_services/analytika_services.dart';
import 'package:fiber_analytika_services/testing.dart';
import 'package:fiber_database/database.dart';
import 'package:fiber_logan/logan.dart';
import 'package:fiber_logan/testing.dart';
import 'package:fiber_observable/observable.dart';
import 'package:fiber_services/src/device/adapters/daemon_analytika_device.dart';
import 'package:fiber_services/src/device/adapters/daemon_job_requirements.dart';
import 'package:fiber_services/src/device/adapters/daemon_logan_device.dart';
import 'package:fiber_services/src/jobs/jobs.dart';
import 'package:fiber_services/src/jobs/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/registry/job_registry.dart';
import 'package:fiber_services/src/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/preferences/preferences.dart';
import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
import 'package:fiber_services/src/service/scope/release_all.dart';
import 'package:fiber_services/src/service/startup/analytika_breadcrumbs_provider.dart';
import 'package:fiber_services/src/service/startup/startup_plan.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// What the generated `FiberServices` runs: the start of the database,
/// `Logan`, the preferences, `Analytika`, the jobs and the services, and
/// their release in the reverse order.
@internal
// The app starts once, from the generated code, so its members are static.
// ignore: avoid_classes_with_only_static_members
abstract final class ServicesStartup {
  /// The [initialize] running or completed, `null` before it and once
  /// [dispose] started.
  static Future<void>? _initializing;

  /// The [dispose] running, `null` when none is.
  static Future<void>? _disposing;

  /// What [isInitialized] shows.
  static final ObservableBoolean _isInitialized = ObservableBoolean();

  /// Whether [initialize] completed and [dispose] was not called since, now
  /// and as it changes; a failed [initialize] leaves it `false`.
  static final Observable<bool> isInitialized = _isInitialized.asObservable();

  /// Opens the database, starts `Logan`, the preferences and `Analytika`,
  /// starts the jobs of [jobRegistry] paused, runs [createServices], then
  /// resumes the jobs.
  ///
  /// Logan, `Analytika` and the jobs read the device through interfaces of
  /// their own; this is where they get `Daemon`, which no other package
  /// reaches.
  ///
  /// The jobs are paused so that a service can enqueue some in its `init()`
  /// without one running before every service is created.
  ///
  /// Calling it again while it runs or once it ran gives the future of the
  /// first call. Called while a [dispose] runs, it starts once that
  /// [dispose] completed. When it throws, what it started is released with
  /// [disposeServices] for the services, and a later call tries again.
  static Future<void> initialize({
    required CreateServices createServices,
    required DisposeServices disposeServices,
    required LoganOptions logan,
    required AnalytikaOptions analytika,
    required JobsOptions jobs,
    required JobRegistry jobRegistry,
    required AnalytikaSender? analytikaSender,
    required CommonDatabase? database,
    required DatabaseKeyStore keys,
    required LoganDeviceSource? loganDevice,
    required AnalytikaDeviceSource? analytikaDevice,
    required PreferencesStorage? preferences,
  }) {
    if (_initializing case final running?) return running;
    final plan = StartupPlan(
      createServices: createServices,
      logan: logan,
      analytika: analytika,
      jobs: jobs,
      jobRegistry: jobRegistry,
      analytikaSender: analytikaSender,
      database: database,
      keys: keys,
      loganDevice: loganDevice,
      analytikaDevice: analytikaDevice,
      preferences: preferences,
    );
    late final Future<void> started;
    started = _startAfterDispose(plan)
        .catchError((Object error, StackTrace stackTrace) async {
          if (identical(_initializing, started)) {
            _initializing = null;
          }
          try {
            await _release(disposeServices);
          } on Object {
            // The error of the start explains more than one of the release.
          }
          Error.throwWithStackTrace(error, stackTrace);
        });
    return _initializing = started;
  }

  /// Stops the jobs, so that no task runs on a service being released, runs
  /// [disposeServices], then releases the preferences, `Analytika` and
  /// `Logan`, which the services can still use while they release.
  ///
  /// Each step runs even when one before it throws, and the first error is
  /// thrown once they all ran. Does nothing before [initialize]. Calling it
  /// again while it runs gives the future of the first call. It waits for
  /// an [initialize] still running, and does not wait for one that
  /// completed, so that it also completes in the fake time of another
  /// widget test.
  static Future<void> dispose(DisposeServices disposeServices) {
    final initializing = _initializing;
    if (initializing == null) return _disposing ?? Future<void>.value();
    _initializing = null;
    late final Future<void> disposing;
    disposing =
        _disposeAfter(
          initializing: initializing,
          disposeServices: disposeServices,
        ).whenComplete(() {
          if (identical(_disposing, disposing)) {
            _disposing = null;
          }
        });
    return _disposing = disposing;
  }

  /// Waits for a [dispose] still running, then starts what [plan] asks.
  static Future<void> _startAfterDispose(StartupPlan plan) async {
    if (_disposing case final disposing?) {
      await disposing.then<void>((_) {}, onError: (Object _) {});
    }
    await _start(plan);
  }

  /// Starts what [plan] asks, each step once the ones it needs are ready.
  static Future<void> _start(StartupPlan plan) async {
    WidgetsFlutterBinding.ensureInitialized();
    // ignore: invalid_use_of_visible_for_testing_member
    await Database.initialize(database: plan.database, keys: plan.keys);
    await Future.wait([
      _startLogan(plan),
      // ignore: invalid_use_of_visible_for_testing_member
      Preferences.initialize(storage: plan.preferences, keys: plan.keys),
      _startAnalytika(plan),
    ]);
    Logan.contextProviders.add(const AnalytikaBreadcrumbsProvider());
    Preferences.store.issues.forEach(_report);
    // ignore: invalid_use_of_internal_member
    await Jobs.initializePaused(
      registry: plan.jobRegistry,
      options: plan.jobs,
      requirements: const DaemonJobRequirements.platform(),
    );
    await plan.createServices();
    Jobs.resume();
    _isInitialized.setTrue();
  }

  /// Starts `Logan` with the options of [plan], on the device a test
  /// describes when it gives one, and on the device read through `daemon`
  /// otherwise.
  static Future<void> _startLogan(StartupPlan plan) {
    if (plan.loganDevice case final device?) {
      // ignore: invalid_use_of_visible_for_testing_member
      return startLoganForTest(options: plan.logan, device: device);
    }
    return Logan.initialize(
      device: const DaemonLoganDevice(),
      keepFor: plan.logan.keepFor,
      printToConsole: plan.logan.printToConsole,
    );
  }

  /// Starts `Analytika` with the options and the sender of [plan], on the
  /// device a test describes when it gives one, and on the device read
  /// through `daemon` otherwise.
  static Future<void> _startAnalytika(StartupPlan plan) {
    if (plan.analytikaDevice case final device?) {
      // ignore: invalid_use_of_visible_for_testing_member
      return startAnalytikaForTest(
        options: plan.analytika,
        sender: plan.analytikaSender,
        device: device,
      );
    }
    final options = plan.analytika;
    return Analytika.initialize(
      device: const DaemonAnalytikaDevice(),
      retentionDays: options.retentionDays,
      sessionTimeout: options.sessionTimeout,
      sender: plan.analytikaSender,
    );
  }

  /// Writes [issue] to the logs; it names keys of preferences, never their
  /// values.
  static void _report(PreferenceEncryptionIssue issue) =>
      Logan.warning(message: issue.message, data: {'issue': issue.name});

  /// Waits for [initializing] when it has not completed, then releases
  /// what it started with [disposeServices] for the services; does nothing
  /// when it failed, since it released what it started itself.
  static Future<void> _disposeAfter({
    required Future<void> initializing,
    required DisposeServices disposeServices,
  }) async {
    if (!_isInitialized.value) {
      try {
        await initializing;
      } on Object {
        return;
      }
    }
    await _release(disposeServices);
  }

  /// Releases the jobs, the services with [disposeServices], the
  /// preferences, `Analytika` and `Logan`, each one even when one before it
  /// throws.
  static Future<void> _release(DisposeServices disposeServices) {
    _isInitialized.setFalse();
    Logan.contextProviders.remove(const AnalytikaBreadcrumbsProvider());
    return releaseAll([
      Jobs.dispose,
      disposeServices,
      Preferences.dispose,
      Analytika.dispose,
      Logan.dispose,
    ]);
  }
}
