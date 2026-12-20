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
import 'dart:ui';

import 'package:fiber_services/src/jobs/engine/current_engine.dart';
import 'package:fiber_services/src/jobs/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/requirement/job_requirements.dart';
import 'package:fiber_services/src/jobs/wake/plan/system_wake.dart';
import 'package:fiber_services/src/jobs/wake/run/wake_channel.dart';
import 'package:fiber_services/src/jobs/wake/run/wake_runner.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Runs the background jobs of [registry] when the system wakes the app
/// for them, with no screen.
///
/// The generated `fiberBackgroundJobs` of `lib/gen/services.g.dart` calls
/// it: the plugin starts that function in an engine of its own when the
/// app is not running, and keeps the engine a short while for the next
/// wake.
@internal
Future<void> runBackgroundJobs({required JobRegistry registry}) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await listenForWakes(
    run: (wake, expired) => drainWake(
      registry: registry,
      wake: wake,
      environment: JobsEnvironment.device(requirements: const JobRequirements.none()),
      expired: expired,
    ),
    isApp: false,
  );
}

/// Runs the wakes of the system in the queue the app started, when the
/// process of the app still runs: the plugin sends them here rather than
/// to an engine of its own.
@internal
Future<void> listenForWakesInApp() => listenForWakes(run: _runInApp, isApp: true);

/// What runs a wake: [WakeReport] once it ended, or the system ended it
/// when `expired` completes.
@internal
typedef WakeRun = Future<WakeReport> Function(SystemWake wake, Future<void> expired);

/// Answers the wakes the plugin sends on [wakeChannel] with [run], and
/// tells the plugin this engine is ready for them, as the app when
/// [isApp].
@internal
Future<void> listenForWakes({required WakeRun run, required bool isApp}) async {
  final expirations = <String, Completer<void>>{};
  wakeChannel.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'runWake':
        final wake = SystemWake.fromMessage(call.arguments as Map<Object?, Object?>);
        final expired = expirations[wake.id] = Completer<void>();
        try {
          return (await run(wake, expired.future)).toMessage();
        } finally {
          expirations.remove(wake.id);
        }
      case 'expireWake':
        final expired = expirations[call.arguments as String];
        if (expired != null && !expired.isCompleted) {
          expired.complete();
        }
        return null;
    }
    throw MissingPluginException('No ${call.method} on ${wakeChannel.name}.');
  });
  await wakeChannel.invokeMethod<void>('ready', {'isApp': isApp});
}

/// Runs [wake] in the queue of the app: reads what another engine wrote,
/// lets the queue run the due background jobs until none is ready or the
/// wake ends, and answers the next wakes.
Future<WakeReport> _runInApp(SystemWake wake, Future<void> expired) async {
  final engine = CurrentEngine.value;
  if (engine == null) return const WakeReport(end: WakeEnd.unavailable);
  if (engine.isPaused) {
    engine.forgetPushedPlan();
    return const WakeReport(end: WakeEnd.paused);
  }
  engine.checkForeignWrites();
  var isExpired = false;
  unawaited(expired.then((_) => isExpired = true));
  while (!isExpired && DateTime.now().toUtc().isBefore(wake.startUntil)) {
    await Future.any([engine.settle(), expired]);
    if (engine.runningCount == 0 && !engine.hasWakeWork) break;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  if (isExpired && WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
    await engine.interrupt(grace: wakeExpirationGrace);
  }
  return WakeReport(end: WakeEnd.drained, plan: engine.wakePlan());
}
