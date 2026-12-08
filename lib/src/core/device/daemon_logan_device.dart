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

import 'package:fiber_logan/logan.dart';
import 'package:fiber_services/src/core/daemon/daemon.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_kind.dart';
import 'package:fiber_services/src/core/daemon/model/power/thermal_state.dart';
import 'package:fiber_services/src/core/daemon/model/resources/cpu_architecture.dart';
import 'package:fiber_services/src/core/daemon/model/resources/device_memory.dart';
import 'package:meta/meta.dart';

/// The device as `daemon` reports it, in the types of logan, which
/// `FiberServices.initialize()` gives `Logan.initialize`.
///
/// logan owns no access to the device: fiber_services, the only package that
/// reads [Daemon], hands it this. Each value is copied field by field, and
/// each enum is mapped value by value to the one of logan with the same
/// name, which is the name the logs store.
///
/// ```dart
/// await Logan.initialize(device: DaemonLoganDevice());
/// ```
@internal
final class DaemonLoganDevice implements LoganDeviceSource {
  final Daemon? _daemon;

  /// The device of [daemon], `Daemon.instance` when it is `null`.
  const DaemonLoganDevice({this._daemon});

  /// The device the values are read from, created on the first read
  /// rather than when Logan starts.
  Daemon get daemon => _daemon ?? Daemon.instance;

  @override
  Future<LogAppReading?> app() async {
    final app = await daemon.app.read();
    if (app == null) return null;
    return LogAppReading(
      name: app.name,
      packageName: app.packageName,
      version: app.version,
      buildNumber: app.buildNumber,
    );
  }

  @override
  Future<LogHardwareReading?> hardware() async {
    final hardware = await daemon.hardware.read();
    if (hardware == null) return null;
    return LogHardwareReading(
      osName: hardware.osName,
      osVersion: hardware.osVersion,
      manufacturer: hardware.manufacturer,
      model: hardware.model,
    );
  }

  @override
  Future<LogCpuReading?> cpu() async {
    final cpu = await daemon.cpu.read();
    if (cpu == null) return null;
    return LogCpuReading(
      architecture: logCpuArchitectureOf(cpu.architecture),
      cores: cpu.cores,
    );
  }

  @override
  Future<LogMemoryReading?> memory() async {
    final memory = await daemon.memory.read();
    return memory == null ? null : _memoryOf(memory);
  }

  @override
  Future<LogStorageReading?> storage() async {
    final storage = await daemon.storage.read();
    if (storage == null) return null;
    return LogStorageReading(
      totalBytes: storage.totalBytes,
      freeBytes: storage.freeBytes,
    );
  }

  @override
  Future<String?> timeZone() async {
    final region = await daemon.region.read();
    return region?.timeZoneId;
  }

  @override
  Stream<LogNetworkReading> get network => daemon.network.stream.map(
    (network) => LogNetworkReading(
      kind: switch (network.kind) {
        final kind? => logNetworkKindOf(kind),
        null => null,
      },
      isOnline: network.isOnline,
    ),
  );

  @override
  Stream<LogBatteryReading> get battery => daemon.battery.stream.map(
    (battery) => LogBatteryReading(
      level: battery.level,
      isCharging: battery.isPluggedIn,
      isPowerSaving: battery.isPowerSaving,
    ),
  );

  @override
  Stream<LogMemoryReading> get memoryChanges =>
      daemon.memory.stream.map(_memoryOf);

  @override
  Stream<LogThermalState> get thermal =>
      daemon.thermal.stream.map(logThermalStateOf);

  static LogMemoryReading _memoryOf(DeviceMemory memory) => LogMemoryReading(
    totalBytes: memory.totalBytes,
    availableBytes: memory.availableBytes,
  );
}

/// The kind of network of logan that has the name of [kind].
@internal
LogNetworkKind logNetworkKindOf(NetworkKind kind) => switch (kind) {
  NetworkKind.none => LogNetworkKind.none,
  NetworkKind.wifi => LogNetworkKind.wifi,
  NetworkKind.cellular => LogNetworkKind.cellular,
  NetworkKind.ethernet => LogNetworkKind.ethernet,
  NetworkKind.other => LogNetworkKind.other,
};

/// The heat of logan that has the name of [state].
@internal
LogThermalState logThermalStateOf(ThermalState state) => switch (state) {
  ThermalState.unknown => LogThermalState.unknown,
  ThermalState.nominal => LogThermalState.nominal,
  ThermalState.fair => LogThermalState.fair,
  ThermalState.serious => LogThermalState.serious,
  ThermalState.critical => LogThermalState.critical,
};

/// The processor architecture of logan that has the name of
/// [architecture].
@internal
LogCpuArchitecture logCpuArchitectureOf(CpuArchitecture architecture) =>
    switch (architecture) {
      CpuArchitecture.arm64 => LogCpuArchitecture.arm64,
      CpuArchitecture.x64 => LogCpuArchitecture.x64,
      CpuArchitecture.x86 => LogCpuArchitecture.x86,
      CpuArchitecture.arm => LogCpuArchitecture.arm,
      CpuArchitecture.other => LogCpuArchitecture.other,
    };
