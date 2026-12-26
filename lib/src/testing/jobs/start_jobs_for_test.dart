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

import 'package:fiber_database/testing.dart';
import 'package:fiber_services/src/jobs/access/jobs.dart';
import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/execution/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/support/clock/system_jobs_clock.dart';
import 'package:fiber_services/src/testing/jobs/fake_job_requirements.dart';
import 'package:fiber_services/src/testing/jobs/jobs_test_clock.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// Starts [Jobs] as `Jobs.initialize()` does, with the jobs of [registry]
/// run as [options] says, in a test.
///
/// Each start keeps nothing from the previous test unless [database] is
/// given. [clock] lets the test move time by hand, [requirements] lets it
/// turn requirements on and off (a `FakeJobRequirements` with all of them
/// met by default), and [random] makes
/// the retry waits predictable. When [isPaused], no job starts before
/// `Jobs.resume()`. [services] gives the tasks the service of their file:
/// `FiberServices.jobService` reads the fake `Services.register` put:
///
/// ```dart
/// Services.register<BackupService>(service: FakeBackupService());
/// await startJobsForTest(registry: FiberServices.jobRegistry, services: FiberServices.jobService);
/// ```
///
/// A test of the whole app starts the jobs with `FiberServices.startForTest()`
/// instead, where the tasks read the services it started and the fakes it
/// registered.
///
/// ```dart
/// setUp(() => startJobsForTest(registry: FiberServices.jobRegistry));
/// tearDown(Jobs.dispose);
/// ```
///
/// It throws what `Jobs.initialize()` throws.
@visibleForTesting
Future<void> startJobsForTest({
  required JobRegistry registry,
  JobsOptions options = const JobsOptions(),
  CommonDatabase? database,
  JobsTestClock? clock,
  JobRequirements? requirements,
  Random? random,
  bool isPaused = false,
  JobServiceLookup? services,
}) => Jobs.initializeWith(
  registry: registry,
  options: options,
  environment: JobsEnvironment(
    database: database ?? inMemoryDatabase(),
    // ignore: invalid_use_of_visible_for_testing_member
    keys: MemoryKeyStore(),
    clock: clock ?? const SystemJobsClock(),
    requirements: requirements ?? FakeJobRequirements(),
    random: random ?? Random(),
    services: services,
  ),
  isPaused: isPaused,
);
