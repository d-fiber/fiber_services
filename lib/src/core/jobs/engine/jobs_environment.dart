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

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/jobs/clock/jobs_clock.dart';
import 'package:fiber_services/src/core/jobs/clock/system_jobs_clock.dart';
import 'package:fiber_services/src/core/jobs/requirement/job_requirements.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// What the queue reads from outside itself: the storage, the time, the
/// requirements of the device and the randomness of the retries.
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

  /// An environment of the given parts.
  const JobsEnvironment({
    required this.database,
    required this.keys,
    required this.clock,
    required this.requirements,
    required this.random,
  });

  /// The device the app runs on: the storage of the app, the real clock,
  /// and the [requirements] the app reads from the device.
  JobsEnvironment.device({required this.requirements})
    : database = null,
      keys = const DatabaseKeyStore.secure(),
      clock = const SystemJobsClock(),
      random = Random();
}
