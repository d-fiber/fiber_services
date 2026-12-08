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

import 'package:fiber_analytika/analytika.dart';
import 'package:fiber_services/src/core/daemon/daemon.dart';
import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_kind.dart';
import 'package:fiber_services/src/core/daemon/model/power/device_battery.dart';
import 'package:fiber_services/src/core/daemon/model/power/thermal_state.dart';
import 'package:fiber_services/src/core/daemon/model/resources/cpu_architecture.dart';
import 'package:meta/meta.dart';

/// The device of `daemon`, as the analytics read it for their runs.
///
/// The analytics own `AnalytikaDeviceSource` and know nothing of `daemon`,
/// so that only fiber_services reaches the native code of the device.
/// `FiberServices.initialize()` gives this source to
/// `Analytika.initialize(device:)`.
///
/// Each reading keeps what the analytics stored before they had their own
/// types: the same enum names, the same battery said plugged in (charging,
/// full or held below full) and low (on battery at 20 % or less).
///
/// ```dart
/// await Analytika.initialize(device: DaemonAnalytikaDevice());
/// ```
@internal
final class DaemonAnalytikaDevice implements AnalytikaDeviceSource {
  final Daemon? _daemon;

  /// The device of `daemon`, `Daemon.instance` when it is left out, read
  /// on the first call rather than when this source is created.
  const DaemonAnalytikaDevice({this._daemon});

  Daemon get _device => _daemon ?? Daemon.instance;

  @override
  Future<AnalytikaAppReading?> app() async {
    final app = await _device.app.read();
    if (app == null) return null;
    return AnalytikaAppReading(
      name: app.name,
      packageName: app.packageName,
      version: app.version,
      buildNumber: app.buildNumber,
    );
  }

  @override
  Future<AnalytikaHardwareReading?> hardware() async {
    final hardware = await _device.hardware.read();
    if (hardware == null) return null;
    return AnalytikaHardwareReading(
      osName: hardware.osName,
      osVersion: hardware.osVersion,
      manufacturer: hardware.manufacturer,
      model: hardware.model,
    );
  }

  @override
  Future<AnalytikaCpuReading?> cpu() async {
    final cpu = await _device.cpu.read();
    if (cpu == null) return null;
    return AnalytikaCpuReading(
      architecture: analytikaCpuArchitectureOf(cpu.architecture),
      cores: cpu.cores,
    );
  }

  @override
  Future<AnalytikaMemoryReading?> memory() async {
    final memory = await _device.memory.read();
    if (memory == null) return null;
    return AnalytikaMemoryReading(totalBytes: memory.totalBytes);
  }

  @override
  Future<AnalytikaStorageReading?> storage() async {
    final storage = await _device.storage.read();
    if (storage == null) return null;
    return AnalytikaStorageReading(
      totalBytes: storage.totalBytes,
      freeBytes: storage.freeBytes,
    );
  }

  @override
  Future<AnalytikaRegionReading?> region() async {
    final region = await _device.region.read();
    if (region == null) return null;
    return AnalytikaRegionReading(timeZoneId: region.timeZoneId);
  }

  @override
  Stream<AnalytikaNetworkReading> get network =>
      _device.network.stream.map(analytikaNetworkOf);

  @override
  Stream<AnalytikaBatteryReading> get battery =>
      _device.battery.stream.map(analytikaBatteryOf);

  @override
  Stream<AnalytikaThermalState> get thermal =>
      _device.thermal.stream.map(analytikaThermalStateOf);

  @override
  Stream<void> get clockChanges => _device.clockChanges.stream;
}

/// [network] as the analytics keep it: its kind and whether the internet
/// answered.
@internal
AnalytikaNetworkReading analytikaNetworkOf(DeviceNetwork network) =>
    AnalytikaNetworkReading(
      kind: switch (network.kind) {
        final NetworkKind kind => analytikaNetworkKindOf(kind),
        null => null,
      },
      isOnline: network.isOnline,
    );

/// [battery] as the analytics keep it, plugged in and low as `daemon`
/// says.
@internal
AnalytikaBatteryReading analytikaBatteryOf(DeviceBattery battery) =>
    AnalytikaBatteryReading(
      level: battery.level,
      isPluggedIn: battery.isPluggedIn,
      isPowerSaving: battery.isPowerSaving,
      isLow: battery.isLow,
    );

/// The value of the analytics of the same name as [kind].
@internal
AnalytikaNetworkKind analytikaNetworkKindOf(NetworkKind kind) => switch (kind) {
  NetworkKind.none => AnalytikaNetworkKind.none,
  NetworkKind.wifi => AnalytikaNetworkKind.wifi,
  NetworkKind.cellular => AnalytikaNetworkKind.cellular,
  NetworkKind.ethernet => AnalytikaNetworkKind.ethernet,
  NetworkKind.other => AnalytikaNetworkKind.other,
};

/// The value of the analytics of the same name as [state].
@internal
AnalytikaThermalState analytikaThermalStateOf(ThermalState state) =>
    switch (state) {
      ThermalState.unknown => AnalytikaThermalState.unknown,
      ThermalState.nominal => AnalytikaThermalState.nominal,
      ThermalState.fair => AnalytikaThermalState.fair,
      ThermalState.serious => AnalytikaThermalState.serious,
      ThermalState.critical => AnalytikaThermalState.critical,
    };

/// The value of the analytics of the same name as [architecture].
@internal
AnalytikaCpuArchitecture analytikaCpuArchitectureOf(
  CpuArchitecture architecture,
) => switch (architecture) {
  CpuArchitecture.arm64 => AnalytikaCpuArchitecture.arm64,
  CpuArchitecture.x64 => AnalytikaCpuArchitecture.x64,
  CpuArchitecture.x86 => AnalytikaCpuArchitecture.x86,
  CpuArchitecture.arm => AnalytikaCpuArchitecture.arm,
  CpuArchitecture.other => AnalytikaCpuArchitecture.other,
};
