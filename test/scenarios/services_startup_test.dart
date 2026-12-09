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
import 'package:fiber_services/src/tooling/services/writing/services_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/startup/generate_startup_services.dart';
import 'support/startup/startup_services.dart';
import 'support/startup/startup_services.g.dart';
import 'support/startup/startup_specs.dart';

Future<void> _startFiber() => FiberServices.initialize(
  log: const LogOptions(printToConsole: false),
  database: sqlite3.openInMemory(),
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
    await _ignoreErrors(FiberServices.dispose);
    await _ignoreErrors(Services.dispose);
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
      await Services.initialize();

      // Assert
      expect(events.first, 'init:first');
      expect(events.last, 'init:dependent');
      expect(events, containsAll(<String>['init:slow', 'init:flaky']));
    });

    test('releases the services in the reverse order of their start, the '
        'lazy one never read left out', () async {
      // Arrange
      await Services.initialize();
      StartupJournal.events.clear();

      // Act
      await Services.dispose();

      // Assert
      final events = StartupJournal.events;
      expect(events.first, 'dispose:dependent');
      expect(events.last, 'dispose:first');
      expect(events, isNot(contains('dispose:lazy')));
      expect(
        events.indexOf('dispose:dependent'),
        lessThan(events.indexOf('dispose:hidden')),
      );
    });

    test(
      'creates a lazy service on its first read and releases it first',
      () async {
        // Arrange
        await Services.initialize();
        final before = StartupJournal.created['lazy'];

        // Act
        final lazy = Services.lazy;
        await Services.dispose();

        // Assert
        expect(before, isNull);
        expect(lazy.plain, isA<PlainService>());
        expect(StartupJournal.created['lazy'], 1);
        expect(
          StartupJournal.events.firstWhere(
            (event) => event.startsWith('dispose'),
          ),
          'dispose:lazy',
        );
      },
    );

    test('a second call once it ran throws before creating anything', () async {
      // Arrange
      await Services.initialize();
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

      // Act
      await Future.wait([Services.initialize(), Services.initialize()]);

      // Assert
      expect(StartupJournal.created.values, everyElement(1));
    });

    test('starts again after a dispose', () async {
      // Arrange
      await Services.initialize();
      await Services.dispose();

      // Act
      await Services.initialize();

      // Assert
      expect(Services.dependent, isA<DependentService>());
      expect(StartupJournal.created['dependent'], 2);
    });

    test(
      'a register before it makes it throw before creating anything',
      () async {
        // Arrange
        Services.register<SlowService>(service: SlowService());
        StartupJournal.created.clear();

        // Act
        final start = Services.initialize();

        // Assert
        await expectLater(start, throwsA(isA<ServiceAlreadyRegisteredError>()));
        expect(StartupJournal.created, isEmpty);
        expect(Services.slow, isA<SlowService>());
      },
    );

    test('an internal service is replaced through register', () async {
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
      expect(register, throwsA(isA<ServiceNotRegistrableError>()));
    });
  });

  group('a failed start', () {
    test('an init that throws releases the services already started, but '
        'not the one that threw, and empties every getter', () async {
      // Arrange
      StartupJournal.failFlakyInit = true;

      // Act
      final start = Services.initialize();

      // Assert
      await expectLater(start, throwsA(isA<StartupFailure>()));
      final disposed = StartupJournal.events
          .where((event) => event.startsWith('dispose'))
          .toList();
      expect(
        disposed,
        containsAll(<String>[
          'dispose:first',
          'dispose:slow',
          'dispose:plain',
          'dispose:hidden',
          'dispose:brokenDispose',
        ]),
      );
      expect(disposed, isNot(contains('dispose:flaky')));
      expect(disposed.last, 'dispose:first');
      expect(() => Services.slow, throwsA(isA<ServicesNotInitializedError>()));
      expect(() => Services.lazy, throwsA(isA<ServicesNotInitializedError>()));
    });

    test('a later call starts again once the cause is fixed', () async {
      // Arrange
      StartupJournal.failFlakyInit = true;
      await _ignoreErrors(Services.initialize);
      StartupJournal.failFlakyInit = false;

      // Act
      await Services.initialize();

      // Assert
      expect(Services.dependent.flaky, isA<FlakyService>());
    });

    test(
      'a constructor that throws releases the services already started',
      () async {
        // Arrange
        StartupJournal.failPlainConstructor = true;

        // Act
        final start = Services.initialize();

        // Assert
        await expectLater(start, throwsA(isA<StartupFailure>()));
        expect(StartupJournal.events, ['init:first', 'dispose:first']);
      },
    );

    test('a release that throws during the cleanup keeps the error of the '
        'start', () async {
      // Arrange
      StartupJournal.failFlakyInit = true;
      StartupJournal.failDispose = true;

      // Act
      final start = Services.initialize();

      // Assert
      await expectLater(
        start,
        throwsA(
          isA<StartupFailure>().having((e) => e.service, 'service', 'flaky'),
        ),
      );
      expect(StartupJournal.events, contains('dispose:first'));
    });
  });

  group('Services.dispose', () {
    test('a dispose before any start does nothing', () async {
      // Arrange
      final events = StartupJournal.events;

      // Act
      await Services.dispose();

      // Assert
      expect(events, isEmpty);
    });

    test('a second dispose releases nothing more', () async {
      // Arrange
      await Services.initialize();
      await Services.dispose();
      StartupJournal.events.clear();

      // Act
      await Services.dispose();

      // Assert
      expect(StartupJournal.events, isEmpty);
    });

    test('a dispose while the start runs waits for it, then releases every '
        'service', () async {
      // Arrange
      StartupJournal.slowDelay = const Duration(milliseconds: 20);
      final start = Services.initialize();

      // Act
      await Services.dispose();

      // Assert
      await start;
      expect(StartupJournal.events, contains('dispose:dependent'));
      expect(() => Services.slow, throwsA(isA<ServicesNotInitializedError>()));
    });

    test(
      'a release that throws still releases the others, then throws',
      () async {
        // Arrange
        await Services.initialize();
        StartupJournal.events.clear();
        StartupJournal.failDispose = true;

        // Act
        final dispose = Services.dispose();

        // Assert
        await expectLater(dispose, throwsA(isA<StartupFailure>()));
        expect(StartupJournal.events, contains('dispose:first'));
        expect(StartupJournal.events, contains('dispose:dependent'));
        expect(
          () => Services.slow,
          throwsA(isA<ServicesNotInitializedError>()),
        );
      },
    );
  });

  group('FiberServices and its state', () {
    test('FiberServices.isInitialized follows a start and a dispose', () async {
      // Arrange
      await _startFiber();
      final started = FiberServices.isInitialized.value;

      // Act
      await FiberServices.dispose();

      // Assert
      expect(started, isTrue);
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Log.isInitialized.value, isFalse);
      expect(Analytika.isInitialized.value, isFalse);
      expect(Preferences.isInitialized.value, isFalse);
    });

    test('FiberServices.isInitialized emits false, true, then false over '
        'one start and dispose', () async {
      // Arrange
      final values = <bool>[];
      final subscription = FiberServices.isInitialized.stream.listen(
        values.add,
      );
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await _startFiber();
      await pumpEventQueue();
      await FiberServices.dispose();
      await pumpEventQueue();

      // Assert
      expect(values, [false, true, false]);
    });

    test(
      'FiberServices.isInitialized stays false when the start fails',
      () async {
        // Arrange
        StartupJournal.failFlakyInit = true;
        final values = <bool>[];
        final subscription = FiberServices.isInitialized.stream.listen(
          values.add,
        );
        addTearDown(subscription.cancel);
        await pumpEventQueue();

        // Act
        await _ignoreErrors(_startFiber);
        await pumpEventQueue();

        // Assert
        expect(FiberServices.isInitialized.value, isFalse);
        expect(values, [false]);
      },
    );

    test('Services.isInitialized follows the services FiberServices '
        'creates', () async {
      // Arrange
      await _startFiber();
      final started = Services.isInitialized.value;

      // Act
      await FiberServices.dispose();

      // Assert
      expect(started, isTrue);
      expect(Services.isInitialized.value, isFalse);
    });

    test('the jobs start paused before the services, run once they are '
        'created, and stop before them', () async {
      // Arrange
      await _startFiber();
      final paused = Jobs.isPaused;

      // Act
      await FiberServices.dispose();

      // Assert
      expect(StartupJournal.jobsPausedAtInit, isTrue);
      expect(paused, isFalse);
      expect(StartupJournal.jobsStartedAtDispose, isFalse);
      expect(Jobs.isInitialized.value, isFalse);
    });

    test('options of the jobs out of their bounds stop the start and '
        'release what it started', () async {
      // Arrange
      Future<void> start() => FiberServices.initialize(
        log: const LogOptions(printToConsole: false),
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
        throwsA(
          isA<JobsException>().having(
            (failure) => failure.code,
            'code',
            JobsErrorCode.invalidOptions,
          ),
        ),
      );
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Log.isInitialized.value, isFalse);
      expect(StartupJournal.events, isEmpty);
    });

    test('a service that throws in its init leaves nothing started, and a '
        'later call starts', () async {
      // Arrange
      StartupJournal.failFlakyInit = true;

      // Act
      final failed = _startFiber();

      // Assert
      await expectLater(failed, throwsA(isA<StartupFailure>()));
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Jobs.isInitialized.value, isFalse);
      expect(Log.isInitialized.value, isFalse);
      expect(Analytika.isInitialized.value, isFalse);
      expect(Preferences.isInitialized.value, isFalse);
      StartupJournal.failFlakyInit = false;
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

    test(
      'a start right after a dispose waits for the dispose to complete',
      () async {
        // Arrange
        await _startFiber();

        // Act
        final dispose = FiberServices.dispose();
        final restart = _startFiber();
        await Future.wait([dispose, restart]);

        // Assert
        expect(FiberServices.isInitialized.value, isTrue);
        expect(Log.isInitialized.value, isTrue);
        expect(StartupJournal.created['first'], 2);
        expect(
          StartupJournal.events.lastIndexOf('dispose:first'),
          lessThan(StartupJournal.events.lastIndexOf('init:first')),
        );
      },
    );

    test('a dispose while the start runs waits for it, then releases '
        'everything', () async {
      // Arrange
      StartupJournal.slowDelay = const Duration(milliseconds: 20);
      final start = _startFiber();

      // Act
      await FiberServices.dispose();

      // Assert
      await start;
      expect(FiberServices.isInitialized.value, isFalse);
      expect(Log.isInitialized.value, isFalse);
      expect(StartupJournal.events, contains('dispose:first'));
    });

    test('two disposes together release once', () async {
      // Arrange
      await _startFiber();
      StartupJournal.events.clear();

      // Act
      await Future.wait([FiberServices.dispose(), FiberServices.dispose()]);

      // Assert
      expect(
        StartupJournal.events.where((event) => event == 'dispose:first'),
        hasLength(1),
      );
    });

    test('a service that throws in its dispose still lets the logs, the '
        'analytics and the preferences be released', () async {
      // Arrange
      await _startFiber();
      StartupJournal.failDispose = true;

      // Act
      final dispose = FiberServices.dispose();

      // Assert
      await expectLater(dispose, throwsA(isA<StartupFailure>()));
      expect(Log.isInitialized.value, isFalse);
      expect(Analytika.isInitialized.value, isFalse);
      expect(Preferences.isInitialized.value, isFalse);
      expect(FiberServices.isInitialized.value, isFalse);
    });

    test('a dispose before any start does nothing', () async {
      // Arrange
      final events = StartupJournal.events;

      // Act
      await FiberServices.dispose();

      // Assert
      expect(events, isEmpty);
      expect(FiberServices.isInitialized.value, isFalse);
    });

    test(
      'a service reads the logs and the device through its getters',
      () async {
        // Arrange
        await _startFiber();

        // Act
        final service = Services.first;

        // Assert
        expect(service.log, isA<LogWriter>());
        expect(service.daemon, same(Daemon.instance));
      },
    );

    test('the logs are ready once the services are, as the runApp of '
        'fiber_app reads them, and the analytics wait for a service to '
        'start them', () async {
      // Act
      await _startFiber();

      // Assert
      expect(FiberServices.isInitialized.value, isTrue);
      expect(Log.isInitialized.value, isTrue);
      expect(Analytika.isInitialized.value, isFalse);
    });

    test('Analytika.initialize() alone records, on the device of the start, '
        'until the services are disposed', () async {
      // Arrange
      await _startFiber();

      // Act
      await Analytika.initialize();

      // Assert
      expect(Analytika.isInitialized.value, isTrue);
      expect(Analytika.sessions.currentId, isNotNull);
      expect(Analytika.runs.current.value, isNotNull);
      await FiberServices.dispose();
      expect(Analytika.isInitialized.value, isFalse);
    });
  });
}
