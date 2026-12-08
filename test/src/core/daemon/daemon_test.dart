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

import '../../../support/daemon/fake_device_source.dart';

void _noop() {}

void main() {
  test('watch follows its topics and is told only about them', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    var networkCalls = 0;
    var batteryCalls = 0;
    daemon
      ..watch(topics: {DaemonTopic.network}, onChange: () => networkCalls++)
      ..watch(topics: {DaemonTopic.battery}, onChange: () => batteryCalls++);
    await pumpEventQueue();
    networkCalls = 0;
    batteryCalls = 0;

    // Act
    source.emit(fakeDevice(49));

    // Assert
    expect(batteryCalls, 1);
    expect(networkCalls, 0);
  });

  test('moving the topics of a subscription moves what is watched', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final subscription = daemon.watch(
      topics: {DaemonTopic.network},
      onChange: _noop,
    );
    await pumpEventQueue();

    // Act
    subscription.topics = {DaemonTopic.thermal};
    await pumpEventQueue();

    // Assert
    expect(daemon.watchedTopics, {DaemonTopic.thermal});
  });

  test('a stream and a subscription share the observers of a part', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final stream = daemon.battery.stream.listen((_) {});
    final subscription = daemon.watch(
      topics: {DaemonTopic.battery},
      onChange: _noop,
    );
    await pumpEventQueue();

    // Act
    subscription.cancel();
    await pumpEventQueue();
    final afterSubscription = daemon.watchedTopics;
    await stream.cancel();
    await pumpEventQueue();

    // Assert
    expect(afterSubscription, {DaemonTopic.battery});
    expect(daemon.watchedTopics, isEmpty);
  });

  test('an override reaches the parts until it is removed', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final levels = <int?>[];
    final stream = daemon.battery.stream.listen(
      (battery) => levels.add(battery.level),
    );
    await pumpEventQueue();
    levels.clear();

    // Act
    daemon.debugOverride(fakeDevice(5));
    source.emit(fakeDevice(60));
    await pumpEventQueue();
    final overridden = [...levels];
    daemon.debugOverride(null);
    await pumpEventQueue();
    await stream.cancel();

    // Assert
    expect(overridden, [5]);
  });
}
