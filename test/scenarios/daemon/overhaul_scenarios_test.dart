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

@TestOn('vm')
library;

import 'dart:async';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_hub.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/battery.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/cpu.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/identity.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/memory.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/network.g.dart';
import 'package:fiber_services/src/core/daemon/native/pigeon_device_source.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/daemon/fake_device_source.dart';
import '../../support/daemon/fake_messenger.dart';
import '../../support/daemon/scenario_device_source.dart';

final IdentityMessage _identity = IdentityMessage(
  app: AppMessage(
    name: 'Demo',
    packageName: 'dev.caleb.demo',
    version: '1.0.0',
    buildNumber: '1',
  ),
  hardware: HardwareMessage(osName: 'Android', osVersion: '14'),
);

BatteryMessage _battery(BatteryStateMessage state) =>
    BatteryMessage(level: 80, state: state, isPowerSaving: false);

final NetworkMessage _wifi = NetworkMessage(
  kind: NetworkKindMessage.wifi,
  reachability: NetworkReachabilityMessage.captive,
  transports: 1 | 8,
  isMetered: false,
  isConstrained: true,
  linkDownstreamKbps: 5000,
);

FakeMessenger _native() => FakeMessenger()
  ..answer(
    channel: 'IdentityHostApi.read',
    value: _identity,
    codec: IdentityHostApi.pigeonChannelCodec,
  )
  ..answer(
    channel: 'BatteryHostApi.listen',
    value: _battery(BatteryStateMessage.notCharging),
    codec: BatteryHostApi.pigeonChannelCodec,
  )
  ..answer(
    channel: 'NetworkHostApi.listen',
    value: _wifi,
    codec: NetworkHostApi.pigeonChannelCodec,
  );

/// A source whose reads never answer.
final class _SilentSource implements DeviceSource {
  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) =>
      Completer<DeviceState?>().future;

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {}
}

void main() {
  group('messages', () {
    test('watching every part of the native code costs one message each, '
        'plus one reset', () async {
      // Arrange
      final messenger = FakeMessenger();
      final source = PigeonDeviceSource(messenger);

      // Act
      await source.listen(topics: DaemonTopic.values.toSet(), onChange: (_) {});

      // Assert
      expect(messenger.sent.first, 'LifecycleHostApi.reset');
      expect(
        messenger.sent.where((call) => call.endsWith('.listen')),
        hasLength(13),
      );
      expect(messenger.sent, hasLength(14));
    });

    test(
      'a part that answers its listen with a value is not read again',
      () async {
        // Arrange
        final messenger = _native();
        final hub = TopicHub(PigeonDeviceSource(messenger))
          ..retain(DaemonTopic.battery)
          ..retain(DaemonTopic.network);

        // Act
        await pumpEventQueue();

        // Assert
        expect(messenger.sent.first, 'LifecycleHostApi.reset');
        expect(messenger.sent.toSet(), {
          'LifecycleHostApi.reset',
          'BatteryHostApi.listen',
          'NetworkHostApi.listen',
          'IdentityHostApi.read',
        });
        expect(messenger.sent, hasLength(4));
        expect(hub.state?.battery?.state, BatteryState.notCharging);
        expect(hub.state?.network?.isCaptive, isTrue);
      },
    );

    test('the reset is sent once, before the first listen only', () async {
      // Arrange
      final messenger = _native();
      final source = PigeonDeviceSource(messenger);

      // Act
      await source.listen(topics: {DaemonTopic.battery}, onChange: (_) {});
      await source.listen(topics: {}, onChange: (_) {});
      await source.listen(topics: {DaemonTopic.network}, onChange: (_) {});

      // Assert
      expect(
        messenger.sent.where((call) => call == 'LifecycleHostApi.reset'),
        hasLength(1),
      );
    });
  });

  group('platform errors', () {
    test('a platform error gives null without failing a test that mocks '
        'the native code', () async {
      // Arrange
      final errors = collectFlutterErrors();
      final messenger = _native()
        ..fail(channel: 'BatteryHostApi.read', code: 'unavailable');

      // Act
      final state = await PigeonDeviceSource(messenger)
          .read({DaemonTopic.battery});

      // Assert
      expect(state?.battery, isNull);
      expect(errors, isEmpty);
    });

    test('a listen whose reset fails still starts the part', () async {
      // Arrange
      final errors = collectFlutterErrors();
      final messenger = _native()
        ..fail(channel: 'LifecycleHostApi.reset', code: 'channel-error');
      final source = PigeonDeviceSource(messenger);

      // Act
      await source.listen(topics: {DaemonTopic.battery}, onChange: (_) {});

      // Assert
      expect(messenger.hasReceiver('BatteryFlutterApi.changed'), isTrue);
      expect(errors, isEmpty);
    });
  });

  group('lazy creation', () {
    test('a part receives changes only while it listens', () async {
      // Arrange
      final messenger = _native();
      final source = PigeonDeviceSource(messenger);
      final before = messenger.hasReceiver('BatteryFlutterApi.changed');

      // Act
      await source.listen(topics: {DaemonTopic.battery}, onChange: (_) {});
      final during = messenger.hasReceiver('BatteryFlutterApi.changed');
      await source.listen(topics: {}, onChange: (_) {});

      // Assert
      expect(before, isFalse);
      expect(during, isTrue);
      expect(messenger.hasReceiver('BatteryFlutterApi.changed'), isFalse);
      expect(messenger.hasReceiver('NetworkFlutterApi.changed'), isFalse);
    });

    test('reading one part sends nothing for the others', () async {
      // Arrange
      final messenger = _native()
        ..answer(
          channel: 'BatteryHostApi.read',
          value: _battery(BatteryStateMessage.charging),
          codec: BatteryHostApi.pigeonChannelCodec,
        );
      final source = PigeonDeviceSource(messenger);

      // Act
      await source.read({DaemonTopic.battery});

      // Assert
      expect(messenger.sent, ['IdentityHostApi.read', 'BatteryHostApi.read']);
    });
  });

  group('message values', () {
    test('the network message carries its reachability, transports and '
        'link', () async {
      // Arrange
      final messenger = _native()
        ..answer(
          channel: 'NetworkHostApi.read',
          value: _wifi,
          codec: NetworkHostApi.pigeonChannelCodec,
        );

      // Act
      final network = (await PigeonDeviceSource(
        messenger,
      ).read({DaemonTopic.network}))?.network;

      // Assert
      expect(network?.reachability, NetworkReachability.captive);
      expect(network?.transports, {
        NetworkTransport.wifi,
        NetworkTransport.vpn,
      });
      expect(network?.isVpn, isTrue);
      expect(network?.isConstrained, isTrue);
      expect(network?.quality.downlinkKbps, 5000);
    });

    test('a processor without a load yet reads a null load', () async {
      // Arrange
      final messenger = _native()
        ..answer(
          channel: 'CpuHostApi.read',
          value: CpuMessage(
            cores: 8,
            model: 'M1',
            architecture: CpuArchitectureMessage.arm64,
          ),
          codec: CpuHostApi.pigeonChannelCodec,
        );

      // Act
      final cpu = (await PigeonDeviceSource(messenger).read({DaemonTopic.cpu}))
          ?.cpu;

      // Assert
      expect(cpu?.cores, 8);
      expect(cpu?.load, isNull);
    });

    test('the memory reports the pressure the system signals', () async {
      // Arrange
      final messenger = _native()
        ..answer(
          channel: 'MemoryHostApi.read',
          value: MemoryMessage(
            totalBytes: 8 << 30,
            pressure: MemoryPressureMessage.critical,
          ),
          codec: MemoryHostApi.pigeonChannelCodec,
        );

      // Act
      final memory = (await PigeonDeviceSource(
        messenger,
      ).read({DaemonTopic.memory}))?.memory;

      // Assert
      expect(memory?.pressure, MemoryPressure.critical);
    });

    test('a battery plugged in but not charging counts as plugged in', () {
      // Arrange
      const battery = DeviceBattery(
        level: 80,
        state: BatteryState.notCharging,
        isPowerSaving: false,
      );

      // Act
      final isPluggedIn = battery.isPluggedIn;

      // Assert
      expect(isPluggedIn, isTrue);
    });

    test('the native code asked to check the network again updates the '
        'part', () async {
      // Arrange
      final messenger = _native()
        ..answer(
          channel: 'NetworkHostApi.revalidate',
          value: _wifi,
          codec: NetworkHostApi.pigeonChannelCodec,
        );
      final source = PigeonDeviceSource(messenger);
      final received = <DeviceState>[];
      await source.listen(
        topics: {DaemonTopic.network},
        onChange: received.add,
      );

      // Act
      final verdict = await source.revalidate();

      // Assert
      expect(verdict?.reachability, NetworkReachability.captive);
      expect(received.single.network?.isCaptive, isTrue);
    });
  });

  group('the device', () {
    testWidgets('a read that never answers gives null after the timeout', (
      tester,
    ) async {
      // Arrange
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      final daemon = Daemon.withSource(source: _SilentSource());
      DeviceBattery? battery = fakeBattery(1);
      var isDone = false;

      // Act
      unawaited(
        daemon.battery.read().then((value) {
          battery = value;
          isDone = true;
        }),
      );
      await tester.pump(TopicHub.callTimeout + const Duration(seconds: 1));
      FlutterError.onError = previous;

      // Assert
      expect(isDone, isTrue);
      expect(battery, isNull);
      expect(errors.single.exception, isA<TimeoutException>());
    });

    test('a failed read keeps the last value', () async {
      // Arrange
      final errors = collectFlutterErrors();
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      await daemon.battery.read();
      source.readFailures = 1;

      // Act
      final failed = await daemon.battery.read();

      // Assert
      expect(failed, isNull);
      expect(daemon.battery.value?.level, 50);
      expect(errors, hasLength(1));
    });

    test('an override can say a part has no value, and removing it reads '
        'the device again', () async {
      // Arrange
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      final levels = <int?>[];
      final subscription = daemon.battery.stream.listen(
        (battery) => levels.add(battery.level),
      );
      await pumpEventQueue();

      // Act
      daemon.debugOverride(
        const DeviceState(app: fakeApp, hardware: DeviceHardware.unknown),
      );
      await pumpEventQueue();
      final during = daemon.battery.value;
      source.device = fakeDevice(20);
      daemon.debugOverride(null);
      await pumpEventQueue();

      // Assert
      expect(during, isNull);
      expect(levels, [50, 20]);
      await subscription.cancel();
    });

    test('a subscription tells which of its topics changed', () async {
      // Arrange
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      final changes = <Set<DaemonTopic>>[];
      late final DaemonSubscription subscription;
      subscription = daemon.watch(
        topics: {DaemonTopic.battery, DaemonTopic.network},
        onChange: () => changes.add(subscription.changedTopics),
      );
      await pumpEventQueue();
      changes.clear();

      // Act
      source.emit(fakeDevice(10));
      await pumpEventQueue();

      // Assert
      expect(changes, [
        {DaemonTopic.battery},
      ]);
      subscription.cancel();
    });

    test('a part created after its topic is watched starts with the value '
        'known', () async {
      // Arrange
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      final subscription = daemon.watch(
        topics: {DaemonTopic.storage},
        onChange: () {},
      );
      source.device = DeviceState(
        storage: DeviceStorage.rounded(totalBytes: 1 << 34, freeBytes: 1 << 33),
        app: fakeApp,
        hardware: DeviceHardware.unknown,
      );
      source.emit(source.device!);
      await pumpEventQueue();

      // Act
      final storage = daemon.storage.value;

      // Assert
      expect(storage, isNotNull);
      subscription.cancel();
    });

    test('isSupported tells the families of each part', () {
      // Arrange
      final daemon = Daemon.withSource(source: ScenarioDeviceSource());
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      // Act
      final supported = {
        'network': daemon.network.isSupported,
        'window': daemon.window.isSupported,
        'thermal': daemon.thermal.isSupported,
        'shakes': daemon.shakes.isSupported,
      };
      debugDefaultTargetPlatformOverride = null;

      // Assert
      expect(supported, {
        'network': true,
        'window': false,
        'thermal': true,
        'shakes': true,
      });
    });

    test(
      'debugReset forgets the values and reads the followed parts again',
      () async {
        // Arrange
        final source = ScenarioDeviceSource();
        final daemon = Daemon.withSource(source: source);
        final subscription = daemon.battery.stream.listen((_) {});
        await pumpEventQueue();
        source.device = fakeDevice(33);

        // Act
        daemon.debugReset();
        await pumpEventQueue();

        // Assert
        expect(daemon.battery.value?.level, 33);
        await subscription.cancel();
      },
    );

    test('dispose ends the streams and stops watching', () async {
      // Arrange
      final source = ScenarioDeviceSource();
      final daemon = Daemon.withSource(source: source);
      var isDone = false;
      daemon.battery.stream.listen((_) {}, onDone: () => isDone = true);
      await pumpEventQueue();

      // Act
      daemon.dispose();
      await pumpEventQueue();

      // Assert
      expect(isDone, isTrue);
      expect(source.listened.last, isEmpty);
    });

    test(
      'the network part refines the network with the reported requests',
      () async {
        // Arrange
        final source = ScenarioDeviceSource()
          ..device = const DeviceState(
            network: DeviceNetwork(
              kind: NetworkKind.wifi,
              reachability: NetworkReachability.online,
              transports: {NetworkTransport.wifi},
              isMetered: false,
            ),
            app: fakeApp,
            hardware: DeviceHardware.unknown,
          );
        final daemon = Daemon.withSource(source: source);

        // Act
        daemon.network.report(
          const RequestOutcome(
            host: 'api.example.com',
            duration: Duration(milliseconds: 60),
            timeToFirstByte: Duration(milliseconds: 50),
          ),
        );
        final network = await daemon.network.read();

        // Assert
        expect(network?.quality.httpRtt, const Duration(milliseconds: 50));
        expect(network?.quality.effectiveType, EffectiveConnectionType.fourG);
      },
    );
  });
}
