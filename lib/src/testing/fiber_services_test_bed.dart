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

import 'package:fiber_service_core/service_core.dart';
import 'package:fiber_services/src/testing/fiber_services_initialize.dart';
import 'package:fiber_services/src/testing/in_memory_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real services of a package, started in memory for one test.
///
/// Use it to test services as the app runs them, without a device or a
/// file on disk. [start] starts them and releases them at the end of the
/// test, and the bed lets the test read what they wrote:
///
/// ```dart
/// test('the cart counts the launches', () async {
///   await FiberServicesTestBed.start(
///     initialize: FiberServices.initialize,
///     dispose: FiberServices.dispose,
///   );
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

  FiberServicesTestBed._(this.preferences);

  /// Starts the services with [initialize], the generated
  /// `FiberServices.initialize`, on a new database in memory, and stops
  /// them with [dispose] at the end of the test.
  ///
  /// Give [preferences] to start with stored values. The logs are not
  /// printed unless [logan] says so. The jobs run on the real clock: set
  /// the network they wait for with `Daemon.instance.debugOverride`.
  ///
  /// In a widget test, call it inside `tester.runAsync`, with a [dispose]
  /// that runs in `tester.runAsync` too:
  ///
  /// ```dart
  /// await tester.runAsync(
  ///   () => FiberServicesTestBed.start(
  ///     initialize: FiberServices.initialize,
  ///     dispose: () async => tester.runAsync(FiberServices.dispose),
  ///   ),
  /// );
  /// ```
  static Future<FiberServicesTestBed> start({
    required FiberServicesInitialize initialize,
    required FiberServicesDispose dispose,
    MemoryPreferencesStorage? preferences,
    LoganOptions logan = const LoganOptions(printToConsole: false),
    AnalytikaOptions analytika = const AnalytikaOptions(),
    JobsOptions jobs = const JobsOptions(),
    AnalytikaSender? analytikaSender,
  }) async {
    final bed = FiberServicesTestBed._(preferences);
    addTearDown(dispose);
    await initialize(
      logan: logan,
      analytika: analytika,
      jobs: jobs,
      analytikaSender: analytikaSender,
      database: bed.database,
      keys: bed.keys,
      // ignore: invalid_use_of_visible_for_testing_member
      loganDevice: const LoganDeviceSource.none(),
      // ignore: invalid_use_of_visible_for_testing_member
      analytikaDevice: const AnalytikaDeviceSource.none(),
      preferences: preferences,
    );
    return bed;
  }
}
