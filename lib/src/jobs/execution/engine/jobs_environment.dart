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

import 'dart:math';

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/lease/presence/engine_presence.dart'
    if (dart.library.js_interop) 'package:fiber_services/src/jobs/lease/presence/engine_presence_web.dart';
import 'package:fiber_services/src/jobs/scheduling/jobs_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/no_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/support/clock/jobs_clock.dart';
import 'package:fiber_services/src/jobs/support/clock/system_jobs_clock.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// What the queue reads from outside itself: the storage, the time, the
/// requirements of the device, the randomness of the retries and the
/// services the tasks read.
///
/// In the app they are the device, with [JobsEnvironment.device]; a test
/// replaces each one with a double through `startJobsForTest`.
@internal
final class JobsEnvironment {
  /// The database to open, `null` for the one of the app. It is ignored
  /// when another package opened the database first.
  final CommonDatabase? database;

  /// Where the key of the database is kept.
  final DatabaseKeyStore keys;

  /// Where the time and the timers come from.
  final JobsClock clock;

  /// Where the requirements are read.
  final JobRequirements requirements;

  /// Where the randomness of the retry waits comes from.
  final Random random;

  /// Where the tasks read the service of their file, `null` for a queue
  /// started without the services.
  final JobServiceLookup? services;

  /// The engines of the queue alive in this process.
  final EnginePresence presence;

  /// Where the wakes of the background jobs are kept.
  final JobsWakeScheduler wakes;

  /// An environment of the given parts.
  JobsEnvironment({
    required this.database,
    required this.keys,
    required this.clock,
    required this.requirements,
    required this.random,
    this.services,
    EnginePresence? presence,
    this.wakes = const NoWakeScheduler(),
  }) : presence = presence ?? EnginePresence();

  /// The device the app runs on: the storage of the app, the real clock,
  /// the [requirements] the app reads from the device, and the [services]
  /// the tasks read.
  JobsEnvironment.device({required this.requirements, this.services, JobsWakeScheduler? wakes})
    : database = null,
      keys = const DatabaseKeyStore.secure(),
      clock = const SystemJobsClock(),
      random = Random(),
      presence = EnginePresence(),
      wakes = wakes ?? const NoWakeScheduler();
}
