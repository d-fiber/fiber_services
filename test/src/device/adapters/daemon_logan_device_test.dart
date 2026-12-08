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
import 'package:fiber_services/src/device/adapters/daemon_logan_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const AppInfo _app = AppInfo(
  name: 'Shop',
  packageName: 'com.example.shop',
  version: '2.4.0',
  buildNumber: '118',
);

const DeviceHardware _hardware = DeviceHardware(
  manufacturer: 'Apple',
  model: 'MacBookPro18,3',
  osName: 'macOS',
  osVersion: '14.4',
);

const DeviceState _state = DeviceState(
  app: _app,
  hardware: _hardware,
  cpu: DeviceCpu(
    cores: 10,
    model: 'Apple M1 Pro',
    architecture: CpuArchitecture.arm64,
  ),
  memory: DeviceMemory(totalBytes: 17179869184, availableBytes: 4194304000),
  storage: DeviceStorage(totalBytes: 494384795648, freeBytes: 104857600000),
  region: DeviceRegion(
    timeZoneId: 'Europe/Paris',
    measurementSystem: MeasurementSystem.metric,
  ),
  network: DeviceNetwork(
    kind: NetworkKind.cellular,
    isOnline: true,
    isMetered: true,
  ),
  battery: DeviceBattery(
    level: 42,
    state: BatteryState.full,
    isPowerSaving: true,
  ),
  thermal: ThermalState.serious,
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  tearDown(() => Daemon.instance.debugOverride(null));

  test('each network kind maps to the one of logan with its name', () {
    // Arrange
    const kinds = NetworkKind.values;

    // Act
    final mapped = [for (final kind in kinds) logNetworkKindOf(kind).name];

    // Assert
    expect(mapped, [for (final kind in kinds) kind.name]);
  });

  test('each thermal state maps to the one of logan with its name', () {
    // Arrange
    const states = ThermalState.values;

    // Act
    final mapped = [for (final state in states) logThermalStateOf(state).name];

    // Assert
    expect(mapped, [for (final state in states) state.name]);
  });

  test('each architecture maps to the one of logan with its name', () {
    // Arrange
    const architectures = CpuArchitecture.values;

    // Act
    final mapped = [
      for (final architecture in architectures)
        logCpuArchitectureOf(architecture).name,
    ];

    // Assert
    expect(mapped, [
      for (final architecture in architectures) architecture.name,
    ]);
  });

  test('the description of a run is read field by field', () async {
    // Arrange
    final device = DaemonLoganDevice(daemon: Daemon.instance);
    Daemon.instance.debugOverride(_state);

    // Act
    final app = await device.app();
    final hardware = await device.hardware();
    final cpu = await device.cpu();
    final memory = await device.memory();
    final storage = await device.storage();
    final timeZone = await device.timeZone();

    // Assert
    expect(
      app,
      const LogAppReading(
        name: 'Shop',
        packageName: 'com.example.shop',
        version: '2.4.0',
        buildNumber: '118',
      ),
    );
    expect(
      hardware,
      const LogHardwareReading(
        osName: 'macOS',
        osVersion: '14.4',
        manufacturer: 'Apple',
        model: 'MacBookPro18,3',
      ),
    );
    expect(
      cpu,
      const LogCpuReading(architecture: LogCpuArchitecture.arm64, cores: 10),
    );
    expect(
      memory,
      const LogMemoryReading(
        totalBytes: 17179869184,
        availableBytes: 4194304000,
      ),
    );
    expect(
      storage,
      const LogStorageReading(
        totalBytes: 494384795648,
        freeBytes: 104857600000,
      ),
    );
    expect(timeZone, 'Europe/Paris');
  });

  test('the changes of the device are read field by field', () async {
    // Arrange
    const device = DaemonLoganDevice();
    Daemon.instance.debugOverride(_state);

    // Act
    final network = await device.network.first;
    final battery = await device.battery.first;
    final memory = await device.memoryChanges.first;
    final thermal = await device.thermal.first;

    // Assert
    expect(
      network,
      const LogNetworkReading(kind: LogNetworkKind.cellular, isOnline: true),
    );
    expect(
      battery,
      const LogBatteryReading(level: 42, isCharging: true, isPowerSaving: true),
      reason: 'A full battery on its charger counts as charging.',
    );
    expect(memory.availableBytes, 4194304000);
    expect(thermal, LogThermalState.serious);
  });

  test('a network of no known kind keeps its kind unknown', () async {
    // Arrange
    const device = DaemonLoganDevice();
    Daemon.instance.debugOverride(
      const DeviceState(
        app: _app,
        hardware: _hardware,
        network: DeviceNetwork(kind: null, isOnline: false, isMetered: null),
      ),
    );

    // Act
    final network = await device.network.first;

    // Assert
    expect(network, const LogNetworkReading(kind: null, isOnline: false));
  });
}
