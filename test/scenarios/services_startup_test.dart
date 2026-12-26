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

import 'dart:io';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/services_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' hide Database;

import '../support/daemon/fake_device_source.dart';
import 'support/startup/generate_startup_services.dart';
import 'support/startup/startup_services.dart';
import 'support/startup/startup_services.g.dart';
import 'support/startup/startup_specs.dart';

Future<void> _startFiber({CommonDatabase? database}) => FiberServices.initialize(
  log: const LogOptions(isPrintingToConsole: false),
  database: database ?? sqlite3.openInMemory(),
  logDevice: const LogDeviceSource.none(),
  analytikaDevice: const AnalytikaDeviceSource.none(),
  preferences: MemoryPreferencesStorage(),
);

Future<void> _ignoreErrors(Future<void> Function() action) async {
  try {
    await action();
  } on Object {
    return;
  }
}

void main() {
  setUp(StartupJournal.reset);
  tearDown(() async {
    StartupJournal.reset();
    await _ignoreErrors(FiberServices.reset);
    await _ignoreErrors(Services.reset);
    Database.reset();
  });

  test('the generated file of these scenarios is the one the builder writes '
      'now', () {
    // Arrange
    final specs = startupSpecs();

    // Act
    final written = writeServices(services: specs);

    // Assert
    expect(
      File(startupServicesPath).readAsStringSync(),
      written,
      reason:
          'Run dart run '
          'test/scenarios/support/startup/generate_startup_services.dart',
    );
  });

  group('Services.initialize', () {
    test('creates each service after the ones it needs, the smaller order '
        'first', () async {
      // Arrange
      final events = StartupJournal.events;

      // Act
      await _startFiber();

      // Assert
      expect(events.first, 'init:first');
      expect(events.last, 'init:dependent');
      expect(events, containsAll(<String>['init:slow', 'init:flaky']));
    });

    test('creates a lazy service on its first read only', () async {
      // Arrange
      await _startFiber();
      final before = StartupJournal.created['lazy'];

      // Act
      final lazy = Services.lazy;

      // Assert
      expect(before, isNull);
      expect(lazy.plain, isA<PlainService>());
      expect(StartupJournal.created['lazy'], 1);
    });

    test('a second call once it ran throws before creating anything', () async {
      // Arrange
      await _startFiber();
      final created = Map.of(StartupJournal.created);

      // Act
      final second = Services.initialize();

      // Assert
      await expectLater(second, throwsA(isA<ServiceAlreadyRegisteredError>()));
      expect(StartupJournal.created, created);
    });

    test('a second call while it runs completes with the first, each '
        'service created once', () async {
      // Arrange
      StartupJournal.slowDelay = const Duration(milliseconds: 20);
      await Database.initialize(database: sqlite3.openInMemory());

      // Act
      await Future.wait([Services.initialize(), Services.initialize()]);

      // Assert
      expect(StartupJournal.created.values, everyElement(1));
    });

    test('a register before it makes it throw before creating anything', () async {
      // Arrange
      Services.register<SlowService>(service: SlowService());
      StartupJournal.created.clear();

      // Act
      final start = Services.initialize();

      // Assert
      await expectLater(start, throwsA(isA<ServiceAlreadyRegisteredError>()));
      expect(StartupJournal.created, isEmpty);
      expect(Services.slow, isA<SlowService>());
    });

    test('an internal service is replaced through register', () {
      // Arrange
      final fake = HiddenService();

      // Act
      Services.register<HiddenService>(service: fake);

      // Assert
      expect(StartupJournal.created['hidden'], 1);
    });

    test('a type no service is read as cannot be registered', () {
      // Arrange
      final service = Object();

      // Act
      void register() => Services.register<Object>(service: service);

      // Assert
      expect(
        register,
        throwsA(
          isA<ServiceNotRegistrableError>().having(
            (error) => error.message,
            'message',
            contains('Services.register<NetworkService>(service: fake)'),
          ),
        ),
      );
    });
  });

  group('a failed start', () {
    test('an init that throws empties every getter', () async {
      // Arrange
      StartupJournal.isFlakyInitFailing = true;

      // Act
      final start = _startFiber();

      // Assert
      await expectLater(start, throwsA(isA<StartupFailure>()));
      expect(() => Services.slow, throwsA(isA<ServicesNotInitializedError>()));
      expect(() => Services.lazy, throwsA(isA<ServicesNotInitializedError>()));
    });

    test('a later call starts again once the cause is fixed', () async {
      // Arrange
      StartupJournal.isFlakyInitFailing = true;
      await _ignoreErrors(_startFiber);
      StartupJournal.isFlakyInitFailing = false;

      // Act
      await _startFiber();

      // Assert
      expect(Services.dependent.flaky, isA<FlakyService>());
    });

    test('a constructor that throws stops the start after the services '
        'already started', () async {
      // Arrange
      StartupJournal.isPlainConstructorFailing = true;

      // Act
      final start = _startFiber();

      // Assert
      await expectLater(start, throwsA(isA<StartupFailure>()));
      expect(StartupJournal.events, ['init:first']);
      expect(() => Services.first, throwsA(isA<ServicesNotInitializedError>()));
    });
  });

  group('Services.reset', () {
    test('forgets every service, so that a getter throws until the next '
        'start', () async {
      // Arrange
      await _startFiber();
      final first = Services.first;

      // Act
      await Services.reset();

      // Assert
      expect(() => Services.first, throwsA(isA<ServicesNotInitializedError>()));
      expect(Services.isInitialized.value, isFalse);
      expect(first, isA<FirstService>());
    });

    test('a reset before any start does nothing', () async {
      // Act
      await Services.reset();

      // Assert
      expect(StartupJournal.events, isEmpty);
      expect(Services.isInitialized.value, isFalse);
    });

    test('forgets the fakes of register too', () async {
      // Arrange
      Services.register<SlowService>(service: SlowService());

      // Act
      await Services.reset();

      // Assert
      expect(() => Services.slow, throwsA(isA<ServicesNotInitializedError>()));
    });

    test('a reset while the start runs waits for it, then forgets every '
        'service', () async {
      // Arrange
      StartupJournal.slowDelay = const Duration(milliseconds: 20);
      await Database.initialize(database: sqlite3.openInMemory());
      final start = Services.initialize();

      // Act
      await Services.reset();

      // Assert
      await start;
      expect(StartupJournal.events, contains('init:dependent'));
      expect(() => Services.slow, throwsA(isA<ServicesNotInitializedError>()));
    });
  });

  group('FiberServices and its state', () {
    test('FiberServices.isInitialized follows a start and a reset', () async {
      // Arrange
      await _startFiber();
      final isStarted = FiberServices.isInitialized.value;

      // Act
      await FiberServices.reset();

      // Assert
      expect(isStarted, isTrue);
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Logan.isInitialized.value, isFalse);
      expect(Analytika.isInitialized.value, isFalse);
      expect(Preferences.isInitialized.value, isFalse);
    });

    test('FiberServices.isInitialized emits false, true, then false over '
        'one start and reset', () async {
      // Arrange
      final values = <bool>[];
      final subscription = FiberServices.isInitialized.stream.listen(values.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await _startFiber();
      await pumpEventQueue();
      await FiberServices.reset();
      await pumpEventQueue();

      // Assert
      expect(values, [false, true, false]);
    });

    test('FiberServices.isInitialized stays false when the start fails', () async {
      // Arrange
      StartupJournal.isFlakyInitFailing = true;
      final values = <bool>[];
      final subscription = FiberServices.isInitialized.stream.listen(values.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await _ignoreErrors(_startFiber);
      await pumpEventQueue();

      // Assert
      expect(FiberServices.isInitialized.value, isFalse);
      expect(values, [false]);
    });

    test('Services.isInitialized follows the services FiberServices '
        'creates', () async {
      // Arrange
      await _startFiber();
      final isStarted = Services.isInitialized.value;

      // Act
      await FiberServices.reset();

      // Assert
      expect(isStarted, isTrue);
      expect(Services.isInitialized.value, isFalse);
    });

    test('the jobs start paused before the services, run once they are '
        'created, and stop at the reset', () async {
      // Arrange
      await _startFiber();
      final isPaused = Jobs.isPaused;

      // Act
      await FiberServices.reset();

      // Assert
      expect(StartupJournal.isJobsPausedAtInit, isTrue);
      expect(isPaused, isFalse);
      expect(Jobs.isInitialized.value, isFalse);
    });

    test('a reset closes the database a service still holds, so the next '
        'start reads its own database', () async {
      // Arrange
      await _startFiber(database: sqlite3.openInMemory());
      await FiberServices.reset();

      // Act
      await _startFiber(database: sqlite3.openInMemory());

      // Assert
      expect(StartupJournal.notesAtInit, isEmpty);
      expect(StartupJournal.created['notes'], 2);
    });

    test('a reset forgets what the device reported, so the next test reads '
        'the device again', () async {
      // Arrange
      await _startFiber();
      Daemon.instance.debugOverride(fakeDevice(10));

      // Act
      await FiberServices.reset();

      // Assert
      expect(Daemon.instance.battery.value, isNot(fakeBattery(10)));
    });

    test('options of the jobs out of their bounds stop the start and '
        'stop what it started', () async {
      // Arrange
      Future<void> start() => FiberServices.initialize(
        log: const LogOptions(isPrintingToConsole: false),
        jobs: const JobsOptions(concurrency: 0),
        database: sqlite3.openInMemory(),
        logDevice: const LogDeviceSource.none(),
        analytikaDevice: const AnalytikaDeviceSource.none(),
        preferences: MemoryPreferencesStorage(),
      );

      // Act
      final failed = start();

      // Assert
      await expectLater(
        failed,
        throwsA(isA<JobsException>().having((failure) => failure.code, 'code', JobsErrorCode.invalidOptions)),
      );
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Logan.isInitialized.value, isFalse);
      expect(StartupJournal.events, isEmpty);
    });

    test('a service that throws in its init leaves nothing started, and a '
        'later call starts', () async {
      // Arrange
      StartupJournal.isFlakyInitFailing = true;

      // Act
      final failed = _startFiber();

      // Assert
      await expectLater(failed, throwsA(isA<StartupFailure>()));
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Jobs.isInitialized.value, isFalse);
      expect(Logan.isInitialized.value, isFalse);
      expect(Analytika.isInitialized.value, isFalse);
      expect(Preferences.isInitialized.value, isFalse);
      StartupJournal.isFlakyInitFailing = false;
      await _startFiber();
      expect(FiberServices.isInitialized.value, isTrue);
    });

    test('two calls together give the same start', () async {
      // Arrange
      StartupJournal.slowDelay = const Duration(milliseconds: 20);

      // Act
      final first = _startFiber();
      final second = _startFiber();
      await Future.wait([first, second]);

      // Assert
      expect(identical(first, second), isTrue);
      expect(StartupJournal.created['first'], 1);
    });

    test('a start right after a reset waits for the reset to complete', () async {
      // Arrange
      await _startFiber();

      // Act
      final reset = FiberServices.reset();
      final restart = _startFiber();
      await Future.wait([reset, restart]);

      // Assert
      expect(FiberServices.isInitialized.value, isTrue);
      expect(Logan.isInitialized.value, isTrue);
      expect(StartupJournal.created['first'], 2);
      expect(Services.first, isA<FirstService>());
    });

    test('a reset while the start runs waits for it, then stops '
        'everything', () async {
      // Arrange
      StartupJournal.slowDelay = const Duration(milliseconds: 20);
      final start = _startFiber();

      // Act
      await FiberServices.reset();

      // Assert
      await start;
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Logan.isInitialized.value, isFalse);
      expect(StartupJournal.events, contains('init:first'));
    });

    test('two resets together stop once', () async {
      // Arrange
      await _startFiber();

      // Act
      final first = FiberServices.reset();
      final second = FiberServices.reset();
      await Future.wait([first, second]);

      // Assert
      expect(identical(first, second), isTrue);
      expect(FiberServices.isInitialized.value, isFalse);
    });

    test('a reset before any start does nothing', () async {
      // Arrange
      final events = StartupJournal.events;

      // Act
      await FiberServices.reset();

      // Assert
      expect(events, isEmpty);
      expect(FiberServices.isInitialized.value, isFalse);
    });

    test('a service reads the logs and the device through its getters', () async {
      // Arrange
      await _startFiber();

      // Act
      final service = Services.first;

      // Assert
      expect(service.log, isA<LogWriter>());
      expect(service.daemon, same(Daemon.instance));
    });

    test('the logs are ready once the services are, as the runApp of '
        'fiber_app reads them, and the analytics wait for a service to '
        'start them', () async {
      // Act
      await _startFiber();

      // Assert
      expect(FiberServices.isInitialized.value, isTrue);
      expect(Logan.isInitialized.value, isTrue);
      expect(Analytika.isInitialized.value, isFalse);
    });

    test('Analytika.initialize() alone records, on the device of the start, '
        'until the reset', () async {
      // Arrange
      await _startFiber();

      // Act
      await Analytika.initialize();

      // Assert
      expect(Analytika.isInitialized.value, isTrue);
      expect(Analytika.sessions.currentId, isNotNull);
      expect(Analytika.runs.current.value, isNotNull);
      await FiberServices.reset();
      expect(Analytika.isInitialized.value, isFalse);
    });
  });
}
