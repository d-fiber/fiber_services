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

import 'support/startup/startup_services.g.dart';

final class _Opened extends AnalytikaEvent {
  static const AnalytikaEventName eventName = AnalytikaEventName('opened');

  const _Opened();

  @override
  AnalytikaEventName get name => eventName;

  @override
  Map<String, Object?> toJson() => const {};
}

final class _Closed extends AnalytikaEvent {
  static const AnalytikaEventName eventName = AnalytikaEventName('closed');

  const _Closed();

  @override
  AnalytikaEventName get name => eventName;

  @override
  Map<String, Object?> toJson() => const {};
}

void main() {
  tearDown(Database.reset);

  test('startForTest starts every service on a database in memory', () async {
    // Act
    final bed = await FiberServices.startForTest();

    // Assert
    expect(FiberServices.isInitialized.value, isTrue);
    expect(bed.database.select('SELECT 1'), hasLength(1));
  });

  testWidgets('startForTest with a tester starts the services in a widget test', (tester) async {
    // Act
    await FiberServices.startForTest(tester: tester);

    // Assert
    expect(FiberServices.isInitialized.value, isTrue);
  });

  test('startForTest hands the stored preferences on', () async {
    // Arrange
    final preferences = MemoryPreferencesStorage({'theme': '"dark"'});

    // Act
    final bed = await FiberServices.startForTest(preferences: preferences);

    // Assert
    expect(bed.preferences, same(preferences));
  });

  test('messagesOfCurrentRun gives the messages of the test, oldest first', () async {
    // Arrange
    await FiberServices.startForTest();

    // Act
    Logan.info(message: 'Opened.');
    Logan.warning(message: 'Closed.');

    // Assert
    expect(Logan.logs.messagesOfCurrentRun, containsAllInOrder(['Opened.', 'Closed.']));
  });

  test('namesOfCurrentSession gives the events of the test in order', () async {
    // Arrange
    await FiberServices.startForTest();
    await Analytika.initialize();

    // Act
    Analytika.events
      ..track(const _Opened())
      ..track(const _Closed());

    // Assert
    expect(Analytika.events.namesOfCurrentSession, [_Opened.eventName, _Closed.eventName]);
  });

  test('namesOfCurrentSession is empty before the analytics start', () {
    // Act
    final names = Analytika.events.namesOfCurrentSession;

    // Assert
    expect(names, isEmpty);
  });

  test('debugNetwork makes the device report the network alone, until the reset', () async {
    // Arrange
    await FiberServices.startForTest();

    // Act
    Daemon.instance.debugNetwork(DeviceNetwork.testCaptive);

    // Assert
    expect(Daemon.instance.network.value, DeviceNetwork.testCaptive);
    expect(Daemon.instance.battery.value, isNull);
  });

  test('the test networks say what they are', () {
    // Assert
    expect(DeviceNetwork.testWifi.isWifi && DeviceNetwork.testWifi.isOnline, isTrue);
    expect(DeviceNetwork.testWifi.isMetered, isFalse);
    expect(DeviceNetwork.testCellular.isCellular && DeviceNetwork.testCellular.isOnline, isTrue);
    expect(DeviceNetwork.testCellular.isMetered, isTrue);
    expect(DeviceNetwork.testCaptive.isCaptive, isTrue);
    expect(DeviceNetwork.testCaptive.isOnline, isFalse);
  });
}
