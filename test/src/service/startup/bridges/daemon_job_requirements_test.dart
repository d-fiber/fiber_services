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
import 'package:fiber_services/src/service/startup/bridges/daemon_job_requirements.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const AppInfo _app = AppInfo(name: 'Jobs', packageName: 'dev.fiber.jobs', version: '1.0.0', buildNumber: '1');

DeviceState _device({
  bool isOnline = true,
  bool? isMetered = false,
  BatteryState battery = BatteryState.discharging,
  int level = 50,
  bool isPowerSaving = false,
  int freeBytes = 8 * DeviceStorage.lowFreeBytes,
}) => DeviceState(
  app: _app,
  hardware: DeviceHardware.unknown,
  network: DeviceNetwork(kind: null, isOnline: isOnline, isMetered: isMetered),
  battery: DeviceBattery(level: level, state: battery, isPowerSaving: isPowerSaving),
  storage: DeviceStorage(totalBytes: 16 * DeviceStorage.lowFreeBytes, freeBytes: freeBytes),
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  tearDown(() => Daemon.instance.debugOverride(null));

  test('the web only supports the network', () {
    // Arrange
    const web = DaemonJobRequirements(isWeb: true);
    const phone = DaemonJobRequirements(isWeb: false);

    // Act
    final onWeb = JobRequirement.values.where(web.supports).toList();
    final onPhone = JobRequirement.values.where(phone.supports).toList();

    // Assert
    expect(onWeb, [JobRequirement.network]);
    expect(onPhone, JobRequirement.values);
  });

  test('each requirement reads its part of the device', () async {
    // Arrange
    final requirements = DaemonJobRequirements(isWeb: false, daemon: Daemon.instance);
    Daemon.instance.debugOverride(_device(isMetered: true, battery: BatteryState.noBattery));

    // Act
    final isNetworkMet = await requirements.key(JobRequirement.network).stream().first;
    final isUnmeteredMet = await requirements.key(JobRequirement.unmeteredNetwork).stream().first;
    final isCharging = await requirements.key(JobRequirement.charging).stream().first;

    // Assert
    expect(isNetworkMet, isTrue);
    expect(isUnmeteredMet, isFalse);
    expect(isCharging, isTrue);
  });

  test('an offline device meets no network requirement', () async {
    // Arrange
    const requirements = DaemonJobRequirements(isWeb: false);
    Daemon.instance.debugOverride(_device(isOnline: false));

    // Act
    final isNetworkMet = await requirements.key(JobRequirement.network).stream().first;
    final isUnmeteredMet = await requirements.key(JobRequirement.unmeteredNetwork).stream().first;

    // Assert
    expect(isNetworkMet, isFalse);
    expect(isUnmeteredMet, isFalse);
  });

  for (final state in BatteryState.values) {
    test('charging is met in the battery state ${state.name} as before', () async {
      // Arrange
      const requirements = DaemonJobRequirements(isWeb: false);
      final isMet =
          state == BatteryState.charging ||
          state == BatteryState.full ||
          state == BatteryState.notCharging ||
          state == BatteryState.noBattery;
      Daemon.instance.debugOverride(_device(battery: state));

      // Act
      final isCharging = await requirements.key(JobRequirement.charging).stream().first;

      // Assert
      expect(isCharging, isMet);
    });
  }

  test('a battery above its low level, without power saving, is not low', () async {
    // Arrange
    const requirements = DaemonJobRequirements(isWeb: false);
    Daemon.instance.debugOverride(_device(level: DeviceBattery.lowLevel + 1));

    // Act
    final isMet = await requirements.key(JobRequirement.batteryNotLow).stream().first;

    // Assert
    expect(isMet, isTrue);
  });

  test('a battery at its low level does not meet batteryNotLow', () async {
    // Arrange
    const requirements = DaemonJobRequirements(isWeb: false);
    Daemon.instance.debugOverride(_device(level: DeviceBattery.lowLevel));

    // Act
    final isMet = await requirements.key(JobRequirement.batteryNotLow).stream().first;

    // Assert
    expect(isMet, isFalse);
  });

  test('the power saving mode does not meet batteryNotLow, whatever the level', () async {
    // Arrange
    const requirements = DaemonJobRequirements(isWeb: false);
    Daemon.instance.debugOverride(_device(level: 90, isPowerSaving: true));

    // Act
    final isMet = await requirements.key(JobRequirement.batteryNotLow).stream().first;

    // Assert
    expect(isMet, isFalse);
  });

  test('a low battery that charges, or no battery, meets batteryNotLow', () async {
    // Arrange
    const requirements = DaemonJobRequirements(isWeb: false);

    // Act
    Daemon.instance.debugOverride(_device(level: 5, battery: BatteryState.charging));
    final isChargingMet = await requirements.key(JobRequirement.batteryNotLow).stream().first;
    Daemon.instance.debugOverride(_device(battery: BatteryState.noBattery));
    final isComputerMet = await requirements.key(JobRequirement.batteryNotLow).stream().first;

    // Assert
    expect(isChargingMet, isTrue);
    expect(isComputerMet, isTrue);
  });

  test('storageNotLow follows the free space of the storage', () async {
    // Arrange
    const requirements = DaemonJobRequirements(isWeb: false);

    // Act
    Daemon.instance.debugOverride(_device(freeBytes: DeviceStorage.lowFreeBytes));
    final isEnoughMet = await requirements.key(JobRequirement.storageNotLow).stream().first;
    Daemon.instance.debugOverride(_device(freeBytes: DeviceStorage.lowFreeBytes - 1));
    final isLowMet = await requirements.key(JobRequirement.storageNotLow).stream().first;

    // Assert
    expect(isEnoughMet, isTrue);
    expect(isLowMet, isFalse);
  });

  test('the new requirements come after the ones already saved', () {
    // Act
    final bits = JobRequirement.values.map((requirement) => requirement.bit).toList();

    // Assert
    expect(bits, [1, 2, 4, 8, 16]);
    expect(JobRequirement.batteryNotLow.index, 3);
    expect(JobRequirement.storageNotLow.index, 4);
  });
}
