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

import 'dart:ui';

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_services/src/device/adapters/daemon_log_device.dart';
import 'package:fiber_services/src/device/daemon.dart';
import 'package:fiber_services/src/diagnostics/device_snapshot_feed.dart';
import 'package:fiber_services/src/diagnostics/native_crash_bridge.dart';
import 'package:fiber_services/src/jobs/background/wake_listener.dart';
import 'package:fiber_services/src/jobs/background/wake_runner.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/execution/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_diagnostics.dart';
import 'package:fiber_services/src/jobs/support/log/job_log.dart';
import 'package:fiber_services/src/service/scope/release_all.dart';
import 'package:fiber_services_blackbox/fiber_services_blackbox.dart';
import 'package:fiber_services_chrono/fiber_services_chrono.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Runs the background jobs of [registry] when the system wakes the app
/// for them, with no screen.
///
/// The generated `fiberBackgroundJobs` of `lib/gen/services.g.dart` calls
/// it: the plugin starts that function in an engine of its own when the
/// app is not running, and keeps the engine a short while for the next
/// wake. Each wake keeps its logs, the timings of its jobs and its crashes
/// with the device of the moment, as the options of the app say.
@internal
Future<void> runBackgroundJobs({required JobRegistry registry}) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final diagnostics = BackgroundDiagnostics();
  await listenForWakes(
    run: (wake, expired) async {
      await diagnostics.enter(wake.diagnostics);
      try {
        return await drainWake(
          registry: registry,
          wake: wake,
          environment: JobsEnvironment.device(requirements: const JobRequirements.none()),
          expired: expired,
        );
      } finally {
        await diagnostics.leave();
      }
    },
    isApp: false,
  );
}

/// The logs, the timings and the crashes of the wakes that run in an engine
/// of their own: started by the first wake, stopped once the last one
/// ended, so that each wake writes them all before the system stops the
/// process.
@internal
final class BackgroundDiagnostics {
  final DeviceSnapshotFeed _snapshots = DeviceSnapshotFeed(daemon: Daemon.instance, native: NativeCrashBridge());
  int _wakes = 0;
  Future<void>? _starting;

  /// Starts the diagnostics as [options] say for one more wake, once.
  ///
  /// A database that cannot open leaves them stopped: the wake reports it
  /// as it opens the queue.
  Future<void> enter(WakeDiagnostics options) {
    _wakes++;
    return _starting ??= _start(options);
  }

  /// Ends one wake, and stops the diagnostics after the last one.
  Future<void> leave() async {
    if (--_wakes > 0) return;
    final starting = _starting;
    _starting = null;
    if (starting == null) return;
    await starting;
    await releaseAll([Chrono.instance.dispose, _snapshots.stop, Blackbox.instance.dispose, Logan.dispose]);
  }

  Future<void> _start(WakeDiagnostics options) async {
    try {
      await Database.initialize(isRecoveryAllowed: false);
      await Logan.initialize(device: const DaemonLogDevice(), keepFor: options.log.keepFor);
      await Blackbox.instance.initialize(options: options.blackbox);
      await Chrono.instance.initialize(options: options.chrono);
      await _snapshots.start();
    } on Object catch (failure, stackTrace) {
      JobLog.unavailable(action: 'keep their diagnostics in a wake', failure: failure, stackTrace: stackTrace);
    }
  }
}
