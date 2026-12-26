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

import 'dart:ui';

import 'package:fiber_blackbox/fiber_blackbox.dart' show nativeCrashContext;
import 'package:fiber_chrono/fiber_chrono.dart' show DeviceSnapshots;
import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/gen/bridge/blackbox/crash.g.dart';
import 'package:fiber_services/src/diagnostics/device_snapshot_feed.dart';
import 'package:fiber_services/src/diagnostics/native_crash_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _RecordingCrashApi implements CrashHostApi {
  final List<String> contexts = [];
  String? pending;
  Exception? failure;

  @override
  Future<String?> takePending() async {
    if (failure case final failure?) throw failure;
    final taken = pending;
    pending = null;
    return taken;
  }

  @override
  Future<void> keepContext(String context) async {
    if (failure case final failure?) throw failure;
    contexts.add(context);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const DeviceState _device = DeviceState(
  network: DeviceNetwork.testCaptive,
  battery: DeviceBattery(level: 14, state: BatteryState.discharging, isPowerSaving: true),
  memory: DeviceMemory(totalBytes: 8000, availableBytes: 1000, pressure: MemoryPressure.warning),
  storage: DeviceStorage(totalBytes: 9000, freeBytes: 500),
  region: DeviceRegion(timeZoneId: 'Europe/Paris', measurementSystem: MeasurementSystem.metric),
  thermal: ThermalState.serious,
  app: AppInfo(name: 'Shop', packageName: 'dev.shop', version: '2.4.0', buildNumber: '118'),
  hardware: DeviceHardware(manufacturer: 'Google', model: 'Pixel 9', osName: 'Android', osVersion: '16'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    Daemon.instance.debugReset();
    DeviceSnapshots.instance.current = DeviceSnapshot.unknown;
  });

  test('the feed builds the snapshot of the device and gives it to the native side', () async {
    // Arrange
    Daemon.instance.debugOverride(_device);
    final api = _RecordingCrashApi();
    final feed = DeviceSnapshotFeed(
      daemon: Daemon.instance,
      native: NativeCrashBridge(api: api),
    );

    // Act
    await feed.start();
    await pumpEventQueue();

    // Assert
    final snapshot = DeviceSnapshots.instance.current;
    expect(snapshot.reachability, SnapshotReachability.captive);
    expect(snapshot.network, SnapshotNetwork.wifi);
    expect(snapshot.batteryLevel, 14);
    expect(snapshot.battery, SnapshotBattery.unplugged);
    expect(snapshot.isPowerSaving, isTrue);
    expect(snapshot.thermal, SnapshotThermal.serious);
    expect(snapshot.memoryPressure, SnapshotMemoryPressure.warning);
    expect(snapshot.availableMemoryBytes, 1000);
    expect(snapshot.freeStorageBytes, 500);
    expect(snapshot.timeZone, 'Europe/Paris');
    expect(snapshot.osName, 'Android');
    expect(snapshot.deviceModel, 'Pixel 9');
    expect(snapshot.appVersion, '2.4.0');
    expect(snapshot.buildNumber, '118');
    expect(api.contexts.last, nativeCrashContext(snapshot));
    await feed.stop();
    await feed.stop();
    expect(DeviceSnapshots.instance.current, DeviceSnapshot.unknown);
  });

  test('a snapshot maps every value of the device, unknown ones left out', () {
    // Arrange
    final states = [BatteryState.charging, BatteryState.full, BatteryState.notCharging, BatteryState.unknown];

    // Act
    final batteries = states
        .map(
          (state) => DeviceSnapshotFeed.snapshotOf(
            network: null,
            battery: DeviceBattery(level: 50, state: state, isPowerSaving: false),
            thermal: ThermalState.unknown,
            memory: null,
            storage: null,
            region: null,
            app: null,
            hardware: DeviceHardware.unknown,
            lifecycle: AppLifecycleState.paused,
            locale: const Locale('fr', 'FR'),
          ),
        )
        .toList();
    final empty = DeviceSnapshotFeed.snapshotOf(
      network: null,
      battery: null,
      thermal: null,
      memory: null,
      storage: null,
      region: null,
      app: null,
      hardware: null,
      lifecycle: null,
      locale: null,
    );

    // Assert
    expect(batteries.map((snapshot) => snapshot.battery).toList(), [
      SnapshotBattery.charging,
      SnapshotBattery.full,
      SnapshotBattery.unplugged,
      null,
    ]);
    expect(batteries.first.isForeground, isFalse);
    expect(batteries.first.locale, 'fr_FR');
    expect(batteries.first.osName, isNull);
    expect(empty, DeviceSnapshot.unknown);
  });

  test('every reachability, network, heat and pressure has its snapshot value', () {
    // Arrange
    DeviceSnapshot of({
      NetworkReachability? reachability,
      NetworkKind? kind,
      ThermalState? thermal,
      MemoryPressure? pressure,
    }) => DeviceSnapshotFeed.snapshotOf(
      network: reachability == null && kind == null
          ? null
          : DeviceNetwork(kind: kind, reachability: reachability ?? NetworkReachability.online, isMetered: null),
      battery: null,
      thermal: thermal,
      memory: pressure == null ? null : DeviceMemory(totalBytes: 1, pressure: pressure),
      storage: null,
      region: null,
      app: null,
      hardware: null,
      lifecycle: AppLifecycleState.resumed,
      locale: null,
    );

    // Act
    final reachabilities = NetworkReachability.values.map((value) => of(reachability: value).reachability).toList();
    final kinds = NetworkKind.values.map((value) => of(kind: value).network).toList();
    final thermals = ThermalState.values.map((value) => of(thermal: value).thermal).toList();
    final pressures = MemoryPressure.values.map((value) => of(pressure: value).memoryPressure).toList();

    // Assert
    expect(reachabilities, SnapshotReachability.values);
    expect(kinds, SnapshotNetwork.values);
    expect(thermals, [null, ...SnapshotThermal.values]);
    expect(pressures, SnapshotMemoryPressure.values);
    expect(of().isForeground, isTrue);
  });

  test('the bridge gives nothing and keeps nothing where the plugin is missing or fails', () async {
    // Arrange
    final api = _RecordingCrashApi()..failure = MissingPluginException();
    final failing = _RecordingCrashApi()..failure = PlatformException(code: 'io');
    final working = _RecordingCrashApi()..pending = '{"kind":"signal"}';

    // Act
    final missing = await NativeCrashBridge(api: api).takePending();
    final failed = await NativeCrashBridge(api: failing).takePending();
    await NativeCrashBridge(api: api).keepContext('{}');
    await NativeCrashBridge(api: failing).keepContext('{}');
    final taken = await NativeCrashBridge(api: working).takePending();

    // Assert
    expect([missing, failed], [null, null]);
    expect(taken, '{"kind":"signal"}');
    expect(api.contexts, isEmpty);
  });
}
