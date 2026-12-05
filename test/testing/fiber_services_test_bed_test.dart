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
  final LoganOptions logan;
  final AnalytikaOptions analytika;
  final JobsOptions jobs;
  final AnalytikaSender? analytikaSender;
  final CommonDatabase? database;
  final DatabaseKeyStore keys;
  final LoganDeviceSource? loganDevice;
  final AnalytikaDeviceSource? analytikaDevice;
  final PreferencesStorage? preferences;

  _Initialization({
    required this.logan,
    required this.analytika,
    required this.jobs,
    required this.analytikaSender,
    required this.database,
    required this.keys,
    required this.loganDevice,
    required this.analytikaDevice,
    required this.preferences,
  });
}

final class _FakeFiberServices {
  final List<_Initialization> initializations = [];
  int disposals = 0;

  Future<void> initialize({
    LoganOptions logan = const LoganOptions(),
    AnalytikaOptions analytika = const AnalytikaOptions(),
    JobsOptions jobs = const JobsOptions(),
    AnalytikaSender? analytikaSender,
    CommonDatabase? database,
    DatabaseKeyStore keys = const DatabaseKeyStore.secure(),
    LoganDeviceSource? loganDevice,
    AnalytikaDeviceSource? analytikaDevice,
    PreferencesStorage? preferences,
  }) async {
    initializations.add(
      _Initialization(
        logan: logan,
        analytika: analytika,
        jobs: jobs,
        analytikaSender: analytikaSender,
        database: database,
        keys: keys,
        loganDevice: loganDevice,
        analytikaDevice: analytikaDevice,
        preferences: preferences,
      ),
    );
  }

  Future<void> dispose() async => disposals++;
}

void main() {
  test('start hands the doubles of the bed to initialize', () async {
    // Arrange
    final fake = _FakeFiberServices();

    // Act
    final bed = await FiberServicesTestBed.start(
      initialize: fake.initialize,
      dispose: fake.dispose,
    );

    // Assert
    final initialization = fake.initializations.single;
    expect(initialization.database, same(bed.database));
    expect(initialization.keys, same(bed.keys));
    expect(initialization.loganDevice, isNotNull);
    expect(initialization.analytikaDevice, isNotNull);
    expect(initialization.preferences, isNull);
    expect(initialization.logan.printToConsole, isFalse);
    expect(initialization.analytikaSender, isNull);
    expect(bed.keys.key, isNull);
  });

  test('start hands the preferences and the options given', () async {
    // Arrange
    final fake = _FakeFiberServices();
    final preferences = MemoryPreferencesStorage({'theme': '"dark"'});
    const logan = LoganOptions(
      keepFor: Duration(days: 2),
      printToConsole: false,
    );
    const jobs = JobsOptions(concurrency: 1);

    // Act
    final bed = await FiberServicesTestBed.start(
      initialize: fake.initialize,
      dispose: fake.dispose,
      preferences: preferences,
      logan: logan,
      jobs: jobs,
    );

    // Assert
    final initialization = fake.initializations.single;
    expect(initialization.preferences, same(preferences));
    expect(bed.preferences, same(preferences));
    expect(initialization.logan, same(logan));
    expect(initialization.jobs, same(jobs));
  });

  test('each start gives a new database', () async {
    // Arrange
    final fake = _FakeFiberServices();
    final first = await FiberServicesTestBed.start(
      initialize: fake.initialize,
      dispose: fake.dispose,
    );

    // Act
    final second = await FiberServicesTestBed.start(
      initialize: fake.initialize,
      dispose: fake.dispose,
    );

    // Assert
    expect(second.database, isNot(same(first.database)));
    expect(second.keys, isNot(same(first.keys)));
  });

  group('dispose', () {
    final fake = _FakeFiberServices();

    test('does not run while the test runs', () async {
      // Act
      await FiberServicesTestBed.start(
        initialize: fake.initialize,
        dispose: fake.dispose,
      );

      // Assert
      expect(fake.disposals, 0);
    });

    test('ran at the end of the test that started the services', () {
      // Act
      final disposals = fake.disposals;

      // Assert
      expect(disposals, 1);
    });
  });
}
