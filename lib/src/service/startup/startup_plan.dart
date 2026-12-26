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

import 'package:fiber_blackbox/fiber_blackbox.dart';
import 'package:fiber_chrono/fiber_chrono.dart';
import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
import 'package:fiber_services_analytika/fiber_services_analytika.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// What one call of the generated `FiberServices.initialize()` asked to
/// start: the options of each package, the services, and what a test
/// replaces.
@internal
final class StartupPlan {
  /// Creates the services, the generated `Services.initialize()`.
  final CreateServices createServices;

  /// How `Logan` keeps and prints its entries.
  final LogOptions log;

  /// How the queue of the jobs runs them.
  final JobsOptions jobs;

  /// How the timings of the service calls are kept.
  final ChronoOptions chrono;

  /// How the crashes are kept.
  final BlackboxOptions blackbox;

  /// The tasks the queue of the jobs can run, written by the builder of
  /// `jobs`.
  final JobRegistry jobRegistry;

  /// Where the tasks read the service of their file, `null` for none.
  final JobServiceLookup? jobServices;

  /// The library of the generated `fiberBackgroundJobs`, which the system
  /// runs for the background jobs, `null` for none.
  final String? backgroundJobsLibrary;

  /// The database a test opens in memory, `null` for the encrypted
  /// database of the app.
  final CommonDatabase? database;

  /// Where the keys of the encrypted database and preferences are kept.
  final DatabaseKeyStore keys;

  /// The device a test describes to `Logan`, `null` to read it through
  /// `daemon`, with `DaemonLogDevice`.
  final LogDeviceSource? logDevice;

  /// The device a test describes to `Analytika`, `null` to read it
  /// through `daemon`, with `DaemonAnalytikaDevice`: the device
  /// `Analytika.initialize()` reads when a service gives it none.
  final AnalytikaDeviceSource? analytikaDevice;

  /// Where a test keeps the preferences, `null` for the database.
  final PreferencesStorage? preferences;

  /// The permissions the services use, found by the build, read before the
  /// first `initialize()`.
  final List<PermissionKind> permissions;

  /// The plan of one start.
  const StartupPlan({
    required this.createServices,
    required this.log,
    required this.jobs,
    required this.chrono,
    required this.blackbox,
    required this.jobRegistry,
    required this.database,
    required this.keys,
    required this.logDevice,
    required this.analytikaDevice,
    required this.preferences,
    this.jobServices,
    this.backgroundJobsLibrary,
    this.permissions = const <PermissionKind>[],
  });
}
