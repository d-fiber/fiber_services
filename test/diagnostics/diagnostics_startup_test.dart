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
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' hide Database;

import '../scenarios/support/startup/startup_services.dart';
import '../scenarios/support/startup/startup_services.g.dart';

Future<void> _startFiber({
  ChronoOptions chrono = const ChronoOptions(),
  BlackboxOptions blackbox = const BlackboxOptions(),
}) => FiberServices.initialize(
  log: const LogOptions(isPrintingToConsole: false),
  chrono: chrono,
  blackbox: blackbox,
  database: sqlite3.openInMemory(),
  logDevice: const LogDeviceSource.none(),
  analytikaDevice: const AnalytikaDeviceSource.none(),
  preferences: MemoryPreferencesStorage(),
);

void main() {
  setUp(StartupJournal.reset);
  tearDown(() async {
    StartupJournal.reset();
    await FiberServices.reset();
    Database.reset();
  });

  test('the start of the services is timed as the root of the calls it makes', () async {
    // Arrange
    await _startFiber();

    // Act
    Chrono.instance.flush();

    // Assert
    final start = Chrono.instance.ofMethod(service: 'Services', method: 'initialize').value.single;
    expect(start.origin, CallOrigin.startup);
    expect(start.parent, isNull);
    expect(Chrono.instance.isRecording.value, isTrue);
    expect(Blackbox.instance.isRecording.value, isTrue);
  });

  test('an error Logan sees uncaught is kept as a crash', () async {
    // Arrange
    await _startFiber();

    // Act
    for (final listener in [...Logan.uncaughtListeners]) {
      listener(
        UncaughtError(
          error: StateError('lost cart'),
          stackTrace: StackTrace.current,
          source: UncaughtErrorSource.platform,
          message: 'Uncaught error.',
        ),
      );
    }

    // Assert
    final crash = Blackbox.instance.latest(1).value.single;
    expect(crash.kind, CrashKind.dart);
    expect(crash.message, 'Bad state: lost cart');
  });

  test('the options reach the timings and the crashes, which stop with the reset', () async {
    // Arrange
    await _startFiber(chrono: const ChronoOptions(isEnabled: false), blackbox: const BlackboxOptions(isEnabled: false));
    final whileStarted = [Chrono.instance.isRecording.value, Blackbox.instance.isRecording.value];

    // Act
    await FiberServices.reset();

    // Assert
    expect(whileStarted, [false, false]);
    expect(Chrono.instance.isRecording.value, isFalse);
    expect(Blackbox.instance.isRecording.value, isFalse);
  });

  test('options out of their bounds stop the start', () async {
    // Arrange
    const chrono = ChronoOptions(keepFor: Duration.zero);

    // Act
    final starting = _startFiber(chrono: chrono);

    // Assert
    await expectLater(
      starting,
      throwsA(isA<ChronoException>().having((error) => error.code, 'code', ChronoErrorCode.invalidOptions)),
    );
  });
}
