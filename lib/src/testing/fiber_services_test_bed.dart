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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/testing/fiber_services_initialize.dart';
import 'package:fiber_services/src/testing/permissions/fake_permissions.dart';
import 'package:fiber_services/src/testing/support/in_memory_database.dart';
import 'package:fiber_services_analytika/testing.dart' show captureTracksForTest, stopCapturingTracksForTest;
import 'package:flutter_test/flutter_test.dart';

/// The real services of a package, started in memory for one test.
///
/// Use it to test services as the app runs them, without a device or a
/// file on disk. `FiberServices.startForTest`, generated in each services
/// package, starts them through [start] and releases them at the end of
/// the test, and the bed lets the test read what they wrote:
///
/// ```dart
/// test('the cart counts the launches', () async {
///   await FiberServices.startForTest();
///
///   expect(Services.cart.cart.launches, 1);
/// });
/// ```
final class FiberServicesTestBed {
  /// The database in memory the services write to, to read what they
  /// wrote with `database.select(...)`.
  final CommonDatabase database = openInMemoryDatabase();

  /// The key store in memory that replaces the key store of the system.
  // ignore: invalid_use_of_visible_for_testing_member
  final MemoryKeyStore keys = MemoryKeyStore();

  /// The storage in memory of the preferences, `null` when they are kept
  /// in [database] as in the app.
  final MemoryPreferencesStorage? preferences;

  /// The permissions the services read and ask, every one
  /// `PermissionStatus.notDetermined` until the test sets it:
  ///
  /// ```dart
  /// bed.permissions.camera.answers = [PermissionStatus.granted];
  /// ```
  final FakePermissions permissions = FakePermissions();

  FiberServicesTestBed._(this.preferences);

  /// Starts the services with [initialize], the generated
  /// `FiberServices.initialize`, on a new database in memory, and stops
  /// them with [reset] at the end of the test.
  ///
  /// Give [preferences] to start with stored values. The logs are not
  /// printed unless [log] says so. The jobs run on the real clock: set
  /// the network they wait for with `Daemon.instance.debugOverride`. A
  /// service that calls `Analytika.initialize()` starts the analytics on a
  /// device that reports nothing, and they record into the same database.
  /// The events of the `@Analytics` groups are kept for the test, which
  /// reads them with `sent`, such as
  /// `Services.analytika.payment.succeeded.sent`.
  ///
  /// In a widget test, give [tester]: the start and the reset then run in
  /// `tester.runAsync`, on the real clock the database and the jobs need,
  /// and not on the fake clock of the test.
  ///
  /// The generated `FiberServices.startForTest` calls it with the
  /// `initialize` and `reset` of the package.
  static Future<FiberServicesTestBed> start({
    required FiberServicesInitialize initialize,
    required FiberServicesReset reset,
    WidgetTester? tester,
    MemoryPreferencesStorage? preferences,
    LogOptions log = const LogOptions(isPrintingToConsole: false),
    JobsOptions jobs = const JobsOptions(),
  }) async {
    final bed = FiberServicesTestBed._(preferences);
    Permissions.instance.debugPlatform(bed.permissions);
    addTearDown(() => Permissions.instance.debugPlatform(null));
    captureTracksForTest();
    addTearDown(stopCapturingTracksForTest);
    if (tester == null) {
      addTearDown(reset);
      await bed._initialize(initialize: initialize, log: log, jobs: jobs);
      return bed;
    }
    addTearDown(() => tester.runAsync(reset));
    await tester.runAsync(() => bed._initialize(initialize: initialize, log: log, jobs: jobs));
    return bed;
  }

  Future<void> _initialize({
    required FiberServicesInitialize initialize,
    required LogOptions log,
    required JobsOptions jobs,
  }) => initialize(
    log: log,
    jobs: jobs,
    database: database,
    keys: keys,
    // ignore: invalid_use_of_visible_for_testing_member
    logDevice: const LogDeviceSource.none(),
    // ignore: invalid_use_of_visible_for_testing_member
    analytikaDevice: const AnalytikaDeviceSource.none(),
    preferences: preferences,
  );
}
