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

import 'dart:async';
import 'dart:ui';

import 'package:fiber_blackbox/fiber_blackbox.dart';
import 'package:fiber_chrono/fiber_chrono.dart';
import 'package:fiber_services/src/device/daemon.dart';
import 'package:fiber_services/src/device/models/identity/app_info.dart';
import 'package:fiber_services/src/device/models/identity/device_hardware.dart';
import 'package:fiber_services/src/device/models/network/device_network.dart';
import 'package:fiber_services/src/device/models/network/network_kind.dart';
import 'package:fiber_services/src/device/models/network/network_reachability.dart';
import 'package:fiber_services/src/device/models/power/battery_state.dart';
import 'package:fiber_services/src/device/models/power/device_battery.dart';
import 'package:fiber_services/src/device/models/power/thermal_state.dart';
import 'package:fiber_services/src/device/models/resources/device_memory.dart';
import 'package:fiber_services/src/device/models/resources/device_storage.dart';
import 'package:fiber_services/src/device/models/resources/memory_pressure.dart';
import 'package:fiber_services/src/device/models/settings/device_region.dart';
import 'package:fiber_services/src/diagnostics/native_crash_bridge.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Keeps `DeviceSnapshots.instance.current` as the device is, from the
/// values `Daemon` already follows, so that a timed call or a crash reads a
/// snapshot already built rather than asking the platform.
///
/// Each change of the network, the battery, the heat, the memory, the
/// storage, the region, the locale or the state of the app builds one new
/// snapshot, and gives it to the native side to write with a crash.
@internal
final class DeviceSnapshotFeed {
  final Daemon _daemon;
  final NativeCrashBridge _native;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  AppLifecycleListener? _lifecycle;
  AppInfo? _app;
  DeviceHardware? _hardware;
  bool _isStarted = false;

  /// The feed of [_daemon], giving each snapshot to [_native].
  DeviceSnapshotFeed({required this._daemon, required this._native});

  /// Reads the app and the system once, follows the rest, and sets the
  /// first snapshot. Calling it while started does nothing.
  Future<void> start() async {
    if (_isStarted) return;
    _isStarted = true;
    _app = await _daemon.app.read();
    _hardware = await _daemon.hardware.read();
    void update(Object? _) => _publish();
    _subscriptions.addAll([
      _daemon.network.stream.listen(update),
      _daemon.battery.stream.listen(update),
      _daemon.thermal.stream.listen(update),
      _daemon.memory.stream.listen(update),
      _daemon.storage.stream.listen(update),
      _daemon.region.stream.listen(update),
    ]);
    _lifecycle = AppLifecycleListener(onStateChange: update);
    _publish();
  }

  /// Stops following the device and forgets the snapshot.
  Future<void> stop() async {
    if (!_isStarted) return;
    _isStarted = false;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _lifecycle?.dispose();
    _lifecycle = null;
    DeviceSnapshots.instance.current = DeviceSnapshot.unknown;
  }

  void _publish() {
    if (!_isStarted) return;
    final snapshot = snapshotOf(
      network: _daemon.network.value,
      battery: _daemon.battery.value,
      thermal: _daemon.thermal.value,
      memory: _daemon.memory.value,
      storage: _daemon.storage.value,
      region: _daemon.region.value,
      app: _app,
      hardware: _hardware,
      lifecycle: WidgetsBinding.instance.lifecycleState,
      locale: PlatformDispatcher.instance.locale,
    );
    if (snapshot == DeviceSnapshots.instance.current) return;
    DeviceSnapshots.instance.current = snapshot;
    unawaited(_native.keepContext(nativeCrashContext(snapshot)));
  }

  /// The snapshot of the values of `Daemon` given, each one `null` when the
  /// platform does not report it.
  static DeviceSnapshot snapshotOf({
    required DeviceNetwork? network,
    required DeviceBattery? battery,
    required ThermalState? thermal,
    required DeviceMemory? memory,
    required DeviceStorage? storage,
    required DeviceRegion? region,
    required AppInfo? app,
    required DeviceHardware? hardware,
    required AppLifecycleState? lifecycle,
    required Locale? locale,
  }) => DeviceSnapshot(
    reachability: switch (network?.reachability) {
      NetworkReachability.offline => SnapshotReachability.offline,
      NetworkReachability.waiting => SnapshotReachability.waiting,
      NetworkReachability.captive => SnapshotReachability.captive,
      NetworkReachability.degraded => SnapshotReachability.degraded,
      NetworkReachability.online => SnapshotReachability.online,
      null => null,
    },
    network: switch (network?.kind) {
      NetworkKind.none => SnapshotNetwork.none,
      NetworkKind.wifi => SnapshotNetwork.wifi,
      NetworkKind.cellular => SnapshotNetwork.cellular,
      NetworkKind.ethernet => SnapshotNetwork.ethernet,
      NetworkKind.other => SnapshotNetwork.other,
      null => null,
    },
    isMetered: network?.isMetered,
    batteryLevel: battery?.level,
    battery: switch (battery?.state) {
      BatteryState.charging => SnapshotBattery.charging,
      BatteryState.full => SnapshotBattery.full,
      BatteryState.discharging || BatteryState.notCharging => SnapshotBattery.unplugged,
      BatteryState.unknown || BatteryState.noBattery || null => null,
    },
    isPowerSaving: battery?.isPowerSaving,
    isForeground: switch (lifecycle) {
      AppLifecycleState.resumed => true,
      null => null,
      _ => false,
    },
    thermal: switch (thermal) {
      ThermalState.nominal => SnapshotThermal.nominal,
      ThermalState.fair => SnapshotThermal.fair,
      ThermalState.serious => SnapshotThermal.serious,
      ThermalState.critical => SnapshotThermal.critical,
      ThermalState.unknown || null => null,
    },
    memoryPressure: switch (memory?.pressure) {
      MemoryPressure.normal => SnapshotMemoryPressure.normal,
      MemoryPressure.warning => SnapshotMemoryPressure.warning,
      MemoryPressure.critical => SnapshotMemoryPressure.critical,
      null => null,
    },
    availableMemoryBytes: memory?.availableBytes,
    freeStorageBytes: storage?.freeBytes,
    locale: locale?.toString(),
    timeZone: region?.timeZoneId,
    osName: switch (hardware?.osName) {
      final name? when name.isNotEmpty => name,
      _ => null,
    },
    osVersion: switch (hardware?.osVersion) {
      final version? when version.isNotEmpty => version,
      _ => null,
    },
    deviceModel: hardware?.model,
    appVersion: app?.version,
    buildNumber: app?.buildNumber,
  );
}
