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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/audio.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/cpu.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/identity.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/memory.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/network.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/region.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/storage.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/window.g.dart';
import 'package:fiber_services/src/core/daemon/native/pigeon_device_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/daemon/fake_device_source.dart';
import '../../support/daemon/fake_messenger.dart';

const int _mebibyte = 1024 * 1024;

FakeMessenger _native({String maker = 'Google'}) => FakeMessenger()
  ..answer(
    channel: 'IdentityHostApi.read',
    value: IdentityMessage(
      app: AppMessage(
        name: 'Demo',
        packageName: 'dev.caleb.demo',
        version: '1.0.0',
        buildNumber: '1',
      ),
      hardware: HardwareMessage(
        manufacturer: maker,
        osName: 'Android',
        osVersion: '14',
      ),
    ),
    codec: IdentityHostApi.pigeonChannelCodec,
  );

Future<DeviceState?> _readWith({
  required FakeMessenger messenger,
  required DaemonTopic topic,
}) => PigeonDeviceSource(messenger).read({topic});

Future<List<T>> _valuesSent<T extends Object>({
  required FakeMessenger messenger,
  required DaemonPart<T> Function(Daemon daemon) part,
  required String channel,
  required MessageCodec<Object?> codec,
  required List<Object> messages,
}) async {
  final daemon = Daemon.withSource(source: PigeonDeviceSource(messenger));
  final values = <T>[];
  part(daemon).stream.listen(values.add);
  await pumpEventQueue();
  for (final message in messages) {
    await messenger.deliver(
      channel: channel,
      message: <Object?>[message],
      codec: codec,
    );
  }
  await pumpEventQueue();
  return values;
}

void main() {
  test('a memory without available bytes reads them as unknown, as an '
      'iOS simulator sends it', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'MemoryHostApi.read',
        value: MemoryMessage(totalBytes: 8000 * _mebibyte),
        codec: MemoryHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.memory,
    );

    // Assert
    expect(state?.memory?.totalBytes, 8000 * _mebibyte);
    expect(state?.memory?.availableBytes, isNull);
  });

  test('a network without a kind reads it as unknown, as a desktop sends '
      'it', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'NetworkHostApi.read',
        value: NetworkMessage(
          reachability: NetworkReachabilityMessage.online,
          transports: 0,
          isMetered: true,
          isConstrained: false,
        ),
        codec: NetworkHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.network,
    );

    // Assert
    expect(state?.network?.kind, isNull);
    expect(state?.network?.isOnline, isTrue);
    expect(state?.network?.isMetered, isTrue);
  });

  test('an infinite load and a volume that is not a number are kept in '
      'range', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'CpuHostApi.read',
        value: CpuMessage(
          cores: 8,
          model: '   ',
          architecture: CpuArchitectureMessage.arm64,
          load: double.infinity,
        ),
        codec: CpuHostApi.pigeonChannelCodec,
      )
      ..answer(
        channel: 'AudioHostApi.read',
        value: AudioMessage(volume: double.nan),
        codec: AudioHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await PigeonDeviceSource(messenger)
        .read({DaemonTopic.cpu, DaemonTopic.audio});

    // Assert
    expect(state?.cpu?.load, 1);
    expect(state?.cpu?.model, isNull);
    expect(state?.audio?.volume, 0);
  });

  test('a free space above the total is kept at the total', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'StorageHostApi.read',
        value: StorageMessage(
          totalBytes: 1000 * _mebibyte,
          freeBytes: 5000 * _mebibyte,
        ),
        codec: StorageHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.storage,
    );

    // Assert
    expect(state?.storage?.totalBytes, 1000 * _mebibyte);
    expect(state?.storage?.freeBytes, 1000 * _mebibyte);
    expect(state?.storage?.usedFraction, 0);
  });

  test('a negative storage is read as an empty one', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'StorageHostApi.read',
        value: StorageMessage(totalBytes: -1, freeBytes: -1),
        codec: StorageHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.storage,
    );

    // Assert
    expect(state?.storage?.totalBytes, 0);
    expect(state?.storage?.freeBytes, 0);
    expect(state?.storage?.usedFraction, 0);
    expect(state?.storage?.isLow, isTrue);
  });

  test('a negative available memory is read as none', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'MemoryHostApi.read',
        value: MemoryMessage(totalBytes: 8000 * _mebibyte, availableBytes: -42),
        codec: MemoryHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.memory,
    );

    // Assert
    expect(state?.memory?.availableBytes, 0);
  });

  test('a few bytes written are not a change of the storage', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'StorageHostApi.read',
        value: StorageMessage(
          totalBytes: 64000 * _mebibyte,
          freeBytes: 2050 * _mebibyte,
        ),
        codec: StorageHostApi.pigeonChannelCodec,
      )
      ..answer(
        channel: 'StorageHostApi.listen',
        value: null,
        codec: StorageHostApi.pigeonChannelCodec,
      );

    // Act
    final values = await _valuesSent<DeviceStorage>(
      messenger: messenger,
      part: (daemon) => daemon.storage,
      channel: 'StorageFlutterApi.changed',
      codec: StorageFlutterApi.pigeonChannelCodec,
      messages: [
        StorageMessage(
          totalBytes: 64000 * _mebibyte,
          freeBytes: 2050 * _mebibyte - 4096,
        ),
        StorageMessage(
          totalBytes: 64000 * _mebibyte,
          freeBytes: 1950 * _mebibyte,
        ),
      ],
    );

    // Assert
    expect(values.map((storage) => storage.freeBytes ~/ _mebibyte), [
      2000,
      1900,
    ]);
  });

  test('an empty time zone id is kept as an unknown time zone', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'RegionHostApi.read',
        value: RegionMessage(timeZoneId: ''),
        codec: RegionHostApi.pigeonChannelCodec,
      );

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.region,
    );

    // Assert
    expect(state?.region?.timeZoneId, isEmpty);
  });

  test('the same time zone sent again, after a daylight saving change, is '
      'not a change', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'RegionHostApi.read',
        value: RegionMessage(timeZoneId: 'Europe/Paris'),
        codec: RegionHostApi.pigeonChannelCodec,
      )
      ..answer(
        channel: 'RegionHostApi.listen',
        value: null,
        codec: RegionHostApi.pigeonChannelCodec,
      );

    // Act
    final values = await _valuesSent<DeviceRegion>(
      messenger: messenger,
      part: (daemon) => daemon.region,
      channel: 'RegionFlutterApi.changed',
      codec: RegionFlutterApi.pigeonChannelCodec,
      messages: [
        RegionMessage(timeZoneId: 'Europe/Paris'),
        RegionMessage(timeZoneId: 'America/New_York'),
        RegionMessage(timeZoneId: 'America/New_York'),
        RegionMessage(timeZoneId: 'Europe/Paris'),
      ],
    );

    // Assert
    expect(values.map((region) => region.timeZoneId), [
      'Europe/Paris',
      'America/New_York',
      'Europe/Paris',
    ]);
  });

  test('odd country codes fall back to the metric system', () {
    // Arrange
    const codes = <String?>[null, '', 'und', '419', 'Latn', 'us', 'gb'];

    // Act
    final systems = codes.map(MeasurementSystem.ofRegion).toList();

    // Assert
    expect(systems, [
      MeasurementSystem.metric,
      MeasurementSystem.metric,
      MeasurementSystem.metric,
      MeasurementSystem.metric,
      MeasurementSystem.metric,
      MeasurementSystem.us,
      MeasurementSystem.uk,
    ]);
  });

  test('a window sequence reports each new state once', () async {
    // Arrange
    final messenger = _native()
      ..answer(
        channel: 'WindowHostApi.read',
        value: WindowMessage(
          isMaximized: false,
          isFullscreen: false,
          isMinimized: false,
        ),
        codec: WindowHostApi.pigeonChannelCodec,
      )
      ..answer(
        channel: 'WindowHostApi.listen',
        value: null,
        codec: WindowHostApi.pigeonChannelCodec,
      );

    // Act
    final values = await _valuesSent<DeviceWindow>(
      messenger: messenger,
      part: (daemon) => daemon.window,
      channel: 'WindowFlutterApi.changed',
      codec: WindowFlutterApi.pigeonChannelCodec,
      messages: [
        WindowMessage(
          isMaximized: true,
          isFullscreen: false,
          isMinimized: false,
        ),
        WindowMessage(
          isMaximized: true,
          isFullscreen: false,
          isMinimized: false,
        ),
        WindowMessage(
          isMaximized: false,
          isFullscreen: false,
          isMinimized: true,
        ),
      ],
    );

    // Assert
    expect(values, const [
      DeviceWindow(isMaximized: false, isFullscreen: false, isMinimized: false),
      DeviceWindow(isMaximized: true, isFullscreen: false, isMinimized: false),
      DeviceWindow(isMaximized: false, isFullscreen: false, isMinimized: true),
    ]);
  });

  test('a blank maker is an unknown maker', () async {
    // Arrange
    final messenger = _native(maker: ' \t ');

    // Act
    final state = await _readWith(
      messenger: messenger,
      topic: DaemonTopic.identity,
    );

    // Assert
    expect(state?.hardware.manufacturer, isNull);
    expect(state?.hardware.osName, 'Android');
  });

  test('the thermal state keeps its last value while asleep', () async {
    // Arrange
    final source = FakeDeviceSource()
      ..device = const DeviceState(
        network: fakeEthernet,
        thermal: ThermalState.serious,
        app: fakeApp,
        hardware: DeviceHardware.unknown,
      );
    final daemon = Daemon.withSource(source: source);
    daemon.network.stream.listen((_) {});
    final subscription = daemon.thermal.stream.listen((_) {});
    await pumpEventQueue();

    // Act
    await subscription.cancel();
    await pumpEventQueue();

    // Assert
    expect(await daemon.thermal.stream.first, ThermalState.serious);
  });

  test('the same battery sent twice is reported once', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final levels = <int?>[];
    var calls = 0;
    daemon.battery.stream.listen((battery) => levels.add(battery.level));
    daemon.watch(topics: {DaemonTopic.battery}, onChange: () => calls++);
    await pumpEventQueue();
    calls = 0;

    // Act
    source
      ..emit(fakeDevice(50))
      ..emit(fakeDevice(50));
    await pumpEventQueue();

    // Assert
    expect(levels, [50]);
    expect(calls, 0);
  });

  test('the battery is low at 20 percent, not at 21', () {
    // Arrange
    const charging = DeviceBattery(
      level: 5,
      state: BatteryState.charging,
      isPowerSaving: false,
    );

    // Act
    final atLimit = fakeBattery(DeviceBattery.lowLevel).isLow;
    final above = fakeBattery(DeviceBattery.lowLevel + 1).isLow;

    // Assert
    expect(atLimit, isTrue);
    expect(above, isFalse);
    expect(charging.isLow, isFalse);
  });

  test('the storage is low under 1 GiB, not at 1 GiB', () {
    // Arrange
    const atLimit = DeviceStorage(
      totalBytes: 64 * 1024 * _mebibyte,
      freeBytes: DeviceStorage.lowFreeBytes,
    );
    const under = DeviceStorage(
      totalBytes: 64 * 1024 * _mebibyte,
      freeBytes: DeviceStorage.lowFreeBytes - 1,
    );

    // Act
    final results = [atLimit.isLow, under.isLow];

    // Assert
    expect(results, [false, true]);
  });
}
