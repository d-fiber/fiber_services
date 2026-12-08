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
import 'package:fiber_services/src/core/daemon/hub/topic_hub.dart';
import 'package:fiber_services/src/core/daemon/source/accessibility_device_source.dart';
import 'package:fiber_services/src/core/daemon/source/routed_device_source.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/daemon/fake_device_source.dart';
import '../../support/daemon/fake_messenger.dart';
import '../../support/daemon/scenario_device_source.dart';

const DeviceAccessibility _largeText = DeviceAccessibility(
  isScreenReaderOn: false,
  isBoldText: false,
  isHighContrast: false,
  isReduceMotion: false,
  isInvertColors: false,
  textScale: 2,
);

const DeviceAccessibility _normalText = DeviceAccessibility(
  isScreenReaderOn: false,
  isBoldText: false,
  isHighContrast: false,
  isReduceMotion: false,
  isInvertColors: false,
  textScale: 1,
);

DeviceState _accessibilityState(DeviceAccessibility accessibility) =>
    DeviceState(
      accessibility: accessibility,
      app: AppInfo.unknown,
      hardware: DeviceHardware.unknown,
    );

void _noop() {}

void main() {
  test('cancelling twice releases the topics once', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final kept = daemon.watch(topics: {DaemonTopic.battery}, onChange: _noop);
    final cancelled = daemon.watch(
      topics: {DaemonTopic.battery},
      onChange: _noop,
    );
    await pumpEventQueue();

    // Act
    cancelled
      ..cancel()
      ..cancel();
    await pumpEventQueue();

    // Assert
    expect(daemon.watchedTopics, {DaemonTopic.battery});
    expect(kept.isCancelled, isFalse);
    expect(cancelled.isCancelled, isTrue);
  });

  test('topics set after a cancel are ignored', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final subscription = daemon.watch(
      topics: {DaemonTopic.battery},
      onChange: _noop,
    )..cancel();
    await pumpEventQueue();

    // Act
    subscription.topics = {DaemonTopic.network};
    await pumpEventQueue();

    // Assert
    expect(daemon.watchedTopics, isEmpty);
    expect(subscription.topics, {DaemonTopic.battery});
  });

  test(
    'a subscription without topics watches nothing and is never told',
    () async {
      // Arrange
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      var calls = 0;
      daemon
        ..watch(topics: {}, onChange: () => calls++)
        ..watch(topics: {DaemonTopic.battery}, onChange: _noop);
      await pumpEventQueue();

      // Act
      source.emit(fakeDevice(10));

      // Assert
      expect(calls, 0);
    },
  );

  test('a release without a retain is ignored', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final hub = TopicHub(source)..retain(DaemonTopic.network);

    // Act
    hub
      ..release(DaemonTopic.battery)
      ..release(DaemonTopic.battery);
    await pumpEventQueue();

    // Assert
    expect(hub.watched, {DaemonTopic.network});
  });

  test('overriding twice and removing twice goes back to the device', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);
    daemon.battery.stream.listen((_) {});
    await pumpEventQueue();

    // Act
    daemon
      ..debugOverride(fakeDevice(1))
      ..debugOverride(fakeDevice(2))
      ..debugOverride(null)
      ..debugOverride(null);
    await pumpEventQueue();

    // Assert
    expect((await daemon.battery.stream.first).level, 50);
    expect(daemon.watchedTopics, {DaemonTopic.battery});
  });

  test('a topic followed during an override is watched once it ends', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source)
      ..debugOverride(fakeDevice(1));
    daemon.battery.stream.listen((_) {});
    await pumpEventQueue();
    final listenedDuringOverride = List.of(source.listened);

    // Act
    daemon.debugOverride(null);
    await pumpEventQueue();

    // Assert
    expect(listenedDuringOverride, isEmpty);
    expect(source.listened.last, {DaemonTopic.battery});
  });

  test(
    'a listen that throws is reported and the next change still applies',
    () async {
      // Arrange
      final errors = collectFlutterErrors();
      final source = ScenarioDeviceSource()..listenFailures = 1;
      final hub = TopicHub(source)..retain(DaemonTopic.battery);
      await pumpEventQueue();

      // Act
      hub.retain(DaemonTopic.network);
      await pumpEventQueue();

      // Assert
      expect(errors.single.exception, isA<SourceFailure>());
      expect(source.listened.last, {DaemonTopic.battery, DaemonTopic.network});
      expect(hub.state?.network, fakeEthernet);
    },
  );

  test(
    'a read that throws is reported and the next change still applies',
    () async {
      // Arrange
      final errors = collectFlutterErrors();
      final source = ScenarioDeviceSource()..readFailures = 1;
      final hub = TopicHub(source)..retain(DaemonTopic.battery);
      await pumpEventQueue();

      // Act
      hub.retain(DaemonTopic.network);
      await pumpEventQueue();

      // Assert
      expect(errors.single.exception, isA<SourceFailure>());
      expect(hub.state?.network, fakeEthernet);
    },
  );

  test(
    'a subscriber that throws does not keep the change from the others',
    () async {
      // Arrange
      final errors = collectFlutterErrors();
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      var calls = 0;
      daemon
        ..watch(
          topics: {DaemonTopic.battery},
          onChange: () => throw StateError('broken'),
        )
        ..watch(topics: {DaemonTopic.battery}, onChange: () => calls++);
      await pumpEventQueue();
      calls = 0;
      errors.clear();

      // Act
      source.emit(fakeDevice(12));
      await pumpEventQueue();

      // Assert
      expect(calls, 1);
      expect((await daemon.battery.stream.first).level, 12);
      expect(errors.single.exception, isA<StateError>());
    },
  );

  test('a subscriber cancelling itself during a change stops alone', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);
    var otherCalls = 0;
    late final DaemonSubscription selfCancelling;
    selfCancelling = daemon.watch(
      topics: {DaemonTopic.battery},
      onChange: () => selfCancelling.cancel(),
    );
    daemon.watch(topics: {DaemonTopic.battery}, onChange: () => otherCalls++);
    await pumpEventQueue();
    otherCalls = 0;

    // Act
    source
      ..emit(fakeDevice(30))
      ..emit(fakeDevice(31));
    await pumpEventQueue();

    // Assert
    expect(selfCancelling.isCancelled, isTrue);
    expect(otherCalls, 2);
  });

  test('two reads at once each ask the device', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    final values = await Future.wait([
      daemon.battery.read(),
      daemon.battery.read(),
    ]);

    // Assert
    expect(values.map((battery) => battery?.level), [50, 50]);
    expect(source.reads, hasLength(2));
  });

  test('the state is null once every topic is released', () async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final subscription = daemon.watch(
      topics: {DaemonTopic.battery},
      onChange: _noop,
    );
    await pumpEventQueue();
    final followed = daemon.state;

    // Act
    subscription.cancel();
    await pumpEventQueue();

    // Assert
    expect(followed?.battery?.level, 50);
    expect(daemon.state, isNull);
    expect((await daemon.battery.stream.first).level, 50);
  });

  test(
    'a change of the platform keeps the accessibility read before',
    () async {
      // Arrange
      final platform = ScenarioDeviceSource();
      final flutter = ScenarioDeviceSource()
        ..device = _accessibilityState(_largeText);
      final daemon = Daemon.withSource(
        source: RoutedDeviceSource(
          platform: platform,
          routes: {DaemonTopic.accessibility: flutter},
        ),
      );
      var calls = 0;
      daemon.watch(
        topics: {DaemonTopic.accessibility},
        onChange: () => calls++,
      );
      daemon.battery.stream.listen((_) {});
      await pumpEventQueue();
      calls = 0;

      // Act
      platform.emit(fakeDevice(20));
      await pumpEventQueue();

      // Assert
      expect(daemon.state?.accessibility, _largeText);
      expect(calls, 0);
    },
  );

  test('the accessibility read again after a sleep is not replaced by the '
      'old one', () async {
    // Arrange
    final platform = ScenarioDeviceSource();
    final flutter = ScenarioDeviceSource();
    final daemon = Daemon.withSource(
      source: RoutedDeviceSource(
        platform: platform,
        routes: {DaemonTopic.accessibility: flutter},
      ),
    );
    daemon.battery.stream.listen((_) {});
    final first = daemon.watch(
      topics: {DaemonTopic.accessibility},
      onChange: _noop,
    );
    await pumpEventQueue();
    flutter.emit(_accessibilityState(_normalText));
    first.cancel();
    await pumpEventQueue();
    flutter.device = _accessibilityState(_largeText);
    daemon.watch(topics: {DaemonTopic.accessibility}, onChange: _noop);
    await pumpEventQueue();

    // Act
    platform.emit(fakeDevice(20));
    await pumpEventQueue();

    // Assert
    expect(daemon.state?.accessibility, _largeText);
  });

  testWidgets('the accessibility observer is added once and removed once', (
    tester,
  ) async {
    // Arrange
    final source = AccessibilityDeviceSource.phone();
    final received = <DeviceState>[];
    await source.listen(
      topics: {DaemonTopic.accessibility},
      onChange: received.add,
    );
    await source.listen(
      topics: {DaemonTopic.accessibility},
      onChange: received.add,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 1.33;
    await source.listen(topics: {}, onChange: received.add);
    await source.listen(topics: {}, onChange: received.add);

    // Act
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // Assert
    expect(received.map((state) => state.accessibility?.textScale), [1.35]);
  });

  testWidgets('the app going to the background keeps the parts awake', (
    tester,
  ) async {
    // Arrange
    final source = ScenarioDeviceSource();
    final daemon = Daemon.withSource(source: source);
    daemon.battery.stream.listen((_) {});
    await tester.pump();

    // Act
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    // Assert
    expect(daemon.watchedTopics, {DaemonTopic.battery});
    expect(source.listened, [
      {DaemonTopic.battery},
    ]);
  });
}
