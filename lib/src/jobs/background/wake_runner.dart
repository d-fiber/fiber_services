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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/src/jobs/background/wake_report.dart';
import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/execution/engine/job_engine.dart';
import 'package:fiber_services/src/jobs/execution/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/scheduling/snapshot_requirements.dart';
import 'package:fiber_services/src/jobs/scheduling/system_wake.dart';
import 'package:fiber_services/src/jobs/support/log/job_log.dart';
import 'package:meta/meta.dart';

/// How long the tasks get to answer once the system ends a wake.
@internal
const Duration wakeExpirationGrace = Duration(milliseconds: 1500);

/// Runs the background jobs of [registry] due in [wake], outside the app,
/// with the storage and the clock of [environment], and answers the next
/// wakes.
///
/// The database opens without ever starting over: a key the system does
/// not give yet, as before the first unlock after a reboot, ends the wake
/// as [WakeUnavailable]. The due background jobs then run until none
/// is ready, or [expired] completes: the system ends the wake, and the
/// attempts still running go back to the queue.
@internal
Future<WakeReport> drainWake({
  required JobRegistry registry,
  required SystemWake wake,
  required JobsEnvironment environment,
  required Future<void> expired,
  JobsOptions options = const JobsOptions(),
}) async {
  try {
    if (environment.database == null) {
      await Database.initialize(isRecoveryAllowed: false);
    }
  } on Object catch (failure, stackTrace) {
    JobLog.unavailable(action: 'open their database in a wake', failure: failure, stackTrace: stackTrace);
    return const WakeUnavailable();
  }
  final JobEngine engine;
  try {
    engine = await JobEngine.open(
      registry: registry,
      options: options,
      environment: JobsEnvironment(
        database: environment.database,
        keys: environment.keys,
        clock: environment.clock,
        requirements: SnapshotRequirements(wake.met),
        random: environment.random,
        presence: environment.presence,
        wakes: environment.wakes,
      ),
      isPaused: false,
      wake: wake,
    );
  } on Object catch (failure, stackTrace) {
    JobLog.unavailable(action: 'start in a wake', failure: failure, stackTrace: stackTrace);
    return const WakeUnavailable();
  }
  var isExpired = false;
  final expiring = expired.then((_) async {
    isExpired = true;
    await engine.interrupt(grace: wakeExpirationGrace);
  });
  try {
    while (!isExpired) {
      await Future.any([engine.settle(), expiring]);
      if (isExpired || (engine.runningCount == 0 && !engine.hasWakeWork)) break;
      await Future<void>.delayed(Duration.zero);
    }
    if (isExpired) {
      await expiring;
    }
    return WakeDrained(engine.wakePlan());
  } finally {
    await engine.dispose();
    engine.store.dao.close();
  }
}
