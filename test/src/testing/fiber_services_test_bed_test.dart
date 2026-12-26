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
import 'package:fiber_services/testing.dart';

final class _Initialization {
  final LogOptions log;
  final JobsOptions jobs;
  final CommonDatabase? database;
  final DatabaseKeyStore keys;
  final LogDeviceSource? logDevice;
  final AnalytikaDeviceSource? analytikaDevice;
  final PreferencesStorage? preferences;

  _Initialization({
    required this.log,
    required this.jobs,
    required this.database,
    required this.keys,
    required this.logDevice,
    required this.analytikaDevice,
    required this.preferences,
  });
}

final class _FakeFiberServices {
  final List<_Initialization> initializations = [];
  int resets = 0;

  Future<void> record({
    LogOptions log = const LogOptions(),
    JobsOptions jobs = const JobsOptions(),
    CommonDatabase? database,
    DatabaseKeyStore keys = const DatabaseKeyStore.secure(),
    LogDeviceSource? logDevice,
    AnalytikaDeviceSource? analytikaDevice,
    PreferencesStorage? preferences,
  }) async => initializations.add(
    _Initialization(
      log: log,
      jobs: jobs,
      database: database,
      keys: keys,
      logDevice: logDevice,
      analytikaDevice: analytikaDevice,
      preferences: preferences,
    ),
  );

  Future<void> start(FiberServicesTestBed bed) => record(
    log: bed.log,
    jobs: bed.jobs,
    database: bed.database,
    keys: bed.keys,
    logDevice: bed.logDevice,
    analytikaDevice: bed.analytikaDevice,
    preferences: bed.preferences,
  );

  Future<void> reset() async => resets++;
}

void main() {
  test('start hands the doubles of the bed to initialize', () async {
    // Arrange
    final fake = _FakeFiberServices();

    // Act
    final bed = await FiberServicesTestBed.start(initialize: fake.start, reset: fake.reset);

    // Assert
    final initialization = fake.initializations.single;
    expect(initialization.database, same(bed.database));
    expect(initialization.keys, same(bed.keys));
    expect(initialization.logDevice, isNotNull);
    expect(initialization.analytikaDevice, isNotNull);
    expect(initialization.preferences, isNull);
    expect(initialization.log.isPrintingToConsole, isFalse);
    expect(bed.keys.key, isNull);
  });

  test('start hands the preferences and the options given', () async {
    // Arrange
    final fake = _FakeFiberServices();
    final preferences = MemoryPreferencesStorage({'theme': '"dark"'});
    const log = LogOptions(keepFor: Duration(days: 2), isPrintingToConsole: false);
    const jobs = JobsOptions(concurrency: 1);

    // Act
    final bed = await FiberServicesTestBed.start(
      initialize: fake.start,
      reset: fake.reset,
      preferences: preferences,
      log: log,
      jobs: jobs,
    );

    // Assert
    final initialization = fake.initializations.single;
    expect(initialization.preferences, same(preferences));
    expect(bed.preferences, same(preferences));
    expect(initialization.log, same(log));
    expect(initialization.jobs, same(jobs));
  });

  test('each start gives a new database', () async {
    // Arrange
    final fake = _FakeFiberServices();
    final first = await FiberServicesTestBed.start(initialize: fake.start, reset: fake.reset);

    // Act
    final second = await FiberServicesTestBed.start(initialize: fake.start, reset: fake.reset);

    // Assert
    expect(second.database, isNot(same(first.database)));
    expect(second.keys, isNot(same(first.keys)));
  });

  group('reset', () {
    final fake = _FakeFiberServices();

    test('does not run while the test runs', () async {
      // Act
      await FiberServicesTestBed.start(initialize: fake.start, reset: fake.reset);

      // Assert
      expect(fake.resets, 0);
    });

    test('ran at the end of the test that started the services', () {
      // Act
      final resets = fake.resets;

      // Assert
      expect(resets, 1);
    });
  });
}
