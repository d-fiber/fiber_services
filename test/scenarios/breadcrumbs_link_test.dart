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

import 'package:fiber_analytika_foundation/recording.dart';
import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/startup/startup_services.g.dart';

Future<void> _startFiber() => FiberServices.initialize(
  logan: const LoganOptions(printToConsole: false),
  database: sqlite3.openInMemory(),
  loganDevice: const LoganDeviceSource.none(),
  analytikaDevice: const AnalytikaDeviceSource.none(),
  preferences: MemoryPreferencesStorage(),
);

/// The screen on top, as the app writes it: a test of the services has no
/// app, so it writes the visit of the screen through the foundation.
final class _Screens implements AnalytikaScreenPort {
  VisitId? _visit;

  @override
  VisitId? get visitId => _visit;

  /// Writes the visit of [name] in the session being recorded, if any.
  void show(String name) {
    final records = AnalytikaLink.records;
    final session = AnalytikaLink.session;
    final time = AnalytikaLink.time;
    if (records == null || session == null || time == null) return;
    _visit = records.insertVisit(
      sessionId: session.id,
      screen: ScreenName(name),
      position: ++session.visits,
      depth: 1,
      arrival: ScreenArrival.push,
      openedAt: time.now(),
      isPingPong: false,
    );
  }

  @override
  void opened() {}

  @override
  void started() {}

  @override
  void sessionStarted({
    required ScreenArrival arrival,
    required DateTime now,
  }) {}

  @override
  void sessionEnded({required ScreenExit exit, required DateTime at}) =>
      _visit = null;

  @override
  void sessionForgotten() => _visit = null;

  @override
  void foreground(bool isForeground) {}

  @override
  void flush({required bool notify}) {}

  @override
  void interaction({required InteractionDraft draft, required DateTime at}) {}

  @override
  void stopping() {}

  @override
  void closed() => _visit = null;
}

final _Screens _screens = _Screens();

/// Shows the screen [name] to the analytics, as the capture of the app
/// does when a navigator pushes it.
Future<void> _show(String name) async {
  AnalytikaLink.attach(_screens);
  _screens.show(name);
  await Future<void>.delayed(Duration.zero);
}

/// The data of the entry written last.
Map<String, Object?>? _lastData() => Logan.logs.latest(1).value.single.data;

void main() {
  tearDown(FiberServices.dispose);

  test('an error log carries the last screens of the analytics', () async {
    // Arrange
    await _startFiber();
    Analytika.consent.grant();
    await _show('/cart');

    // Act
    Logan.error(message: 'The payment failed.');

    // Assert
    final trail = _lastData()!['analytika']! as Map<String, Object?>;
    final screens = trail['screens']! as List<Object?>;
    expect((screens.single! as Map<String, Object?>)['screen'], '/cart');
    expect(trail['taps'], isEmpty);
  });

  test('a fatal log carries them too', () async {
    // Arrange
    await _startFiber();
    Analytika.consent.grant();
    await _show('/home');

    // Act
    Logan.fatal(message: 'The app cannot go on.');

    // Assert
    expect(_lastData(), contains('analytika'));
  });

  test('an info log carries nothing', () async {
    // Arrange
    await _startFiber();
    Analytika.consent.grant();
    await _show('/home');

    // Act
    Logan.info(message: 'Saved.');

    // Assert
    expect(_lastData(), isNull);
  });

  test('without the consent an error log carries nothing', () async {
    // Arrange
    await _startFiber();
    await _show('/home');

    // Act
    Logan.error(message: 'The payment failed.');

    // Assert
    expect(_lastData(), isNull);
  });

  test('the link is removed with the services', () async {
    // Arrange
    await _startFiber();

    // Act
    await FiberServices.dispose();

    // Assert
    expect(Logan.contextProviders, isEmpty);
  });
}
