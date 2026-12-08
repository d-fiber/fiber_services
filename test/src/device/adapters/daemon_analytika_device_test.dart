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
import 'package:fiber_services/src/device/adapters/daemon_analytika_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A device whose every part the analytics read is known.
const DeviceState _device = DeviceState(
  network: DeviceNetwork(
    kind: NetworkKind.cellular,
    isOnline: false,
    isMetered: true,
  ),
  battery: DeviceBattery(
    level: 15,
    state: BatteryState.discharging,
    isPowerSaving: true,
  ),
  storage: DeviceStorage(totalBytes: 137438953472, freeBytes: 68719476736),
  memory: DeviceMemory(totalBytes: 8589934592, availableBytes: 4294967296),
  region: DeviceRegion(
    timeZoneId: 'Europe/Paris',
    measurementSystem: MeasurementSystem.metric,
  ),
  cpu: DeviceCpu(cores: 10, model: null, architecture: CpuArchitecture.arm64),
  thermal: ThermalState.serious,
  app: AppInfo(
    name: 'Shop',
    packageName: 'com.example.shop',
    version: '1.4.0',
    buildNumber: '42',
  ),
  hardware: DeviceHardware(
    manufacturer: 'Google',
    model: 'Pixel 8',
    osName: 'Android',
    osVersion: '15',
  ),
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  tearDown(() => Daemon.instance.debugOverride(null));

  test('each kind of network keeps its name', () {
    // Arrange
    const kinds = NetworkKind.values;

    // Act
    final names = [for (final kind in kinds) analytikaNetworkKindOf(kind).name];

    // Assert
    expect(names, [for (final kind in kinds) kind.name]);
  });

  test('each heat keeps its name', () {
    // Arrange
    const states = ThermalState.values;

    // Act
    final names = [
      for (final state in states) analytikaThermalStateOf(state).name,
    ];

    // Assert
    expect(names, [for (final state in states) state.name]);
  });

  test('each processor architecture keeps its name', () {
    // Arrange
    const architectures = CpuArchitecture.values;

    // Act
    final names = [
      for (final architecture in architectures)
        analytikaCpuArchitectureOf(architecture).name,
    ];

    // Assert
    expect(names, [
      for (final architecture in architectures) architecture.name,
    ]);
  });

  test('a battery in each state is plugged in and low as daemon says', () {
    // Arrange
    final batteries = [
      for (final state in BatteryState.values)
        for (final level in <int?>[null, 5, 20, 21, 100])
          DeviceBattery(level: level, state: state, isPowerSaving: false),
    ];

    // Act
    final readings = batteries.map(analytikaBatteryOf).toList();

    // Assert
    for (var index = 0; index < batteries.length; index++) {
      final battery = batteries[index];
      final reading = readings[index];
      expect(reading.isPluggedIn, battery.isPluggedIn, reason: '$battery');
      expect(reading.isLow, battery.isLow, reason: '$battery');
      expect(reading.level, battery.level, reason: '$battery');
    }
  });

  test('a network without a kind stays without one', () {
    // Arrange
    const network = DeviceNetwork(kind: null, isOnline: true, isMetered: null);

    // Act
    final reading = analytikaNetworkOf(network);

    // Assert
    expect(reading.kind, isNull);
    expect(reading.isOnline, isTrue);
  });

  test('the readings of the device carry each value it reports', () async {
    // Arrange
    Daemon.instance.debugOverride(_device);
    const source = DaemonAnalytikaDevice();

    // Act
    final app = await source.app();
    final hardware = await source.hardware();
    final cpu = await source.cpu();
    final memory = await source.memory();
    final storage = await source.storage();
    final region = await source.region();

    // Assert
    expect(app?.name, 'Shop');
    expect(app?.packageName, 'com.example.shop');
    expect(app?.version, '1.4.0');
    expect(app?.buildNumber, '42');
    expect(hardware?.osName, 'Android');
    expect(hardware?.osVersion, '15');
    expect(hardware?.manufacturer, 'Google');
    expect(hardware?.model, 'Pixel 8');
    expect(cpu?.architecture, AnalytikaCpuArchitecture.arm64);
    expect(cpu?.cores, 10);
    expect(memory?.totalBytes, 8589934592);
    expect(storage?.totalBytes, 137438953472);
    expect(storage?.freeBytes, 68719476736);
    expect(region?.timeZoneId, 'Europe/Paris');
  });

  test(
    'the streams of the device carry its network, battery and heat',
    () async {
      // Arrange
      Daemon.instance.debugOverride(_device);
      const source = DaemonAnalytikaDevice();

      // Act
      final network = await source.network.first;
      final battery = await source.battery.first;
      final thermal = await source.thermal.first;

      // Assert
      expect(network.kind, AnalytikaNetworkKind.cellular);
      expect(network.isOnline, isFalse);
      expect(battery.level, 15);
      expect(battery.isPluggedIn, isFalse);
      expect(battery.isPowerSaving, isTrue);
      expect(battery.isLow, isTrue);
      expect(thermal, AnalytikaThermalState.serious);
    },
  );
}
