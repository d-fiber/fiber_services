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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:fiber_services/src/device/model/daemon_topic.dart';
import 'package:fiber_services/src/device/model/identity/app_info.dart';
import 'package:fiber_services/src/device/model/identity/device_hardware.dart';
import 'package:fiber_services/src/device/model/interaction/device_audio.dart';
import 'package:fiber_services/src/device/model/interaction/device_peripherals.dart';
import 'package:fiber_services/src/device/model/interaction/device_window.dart';
import 'package:fiber_services/src/device/model/network/device_network.dart';
import 'package:fiber_services/src/device/model/power/device_battery.dart';
import 'package:fiber_services/src/device/model/power/thermal_state.dart';
import 'package:fiber_services/src/device/model/resources/device_cpu.dart';
import 'package:fiber_services/src/device/model/resources/device_memory.dart';
import 'package:fiber_services/src/device/model/resources/device_storage.dart';
import 'package:fiber_services/src/device/model/settings/device_access.dart';
import 'package:fiber_services/src/device/model/settings/device_accessibility.dart';
import 'package:fiber_services/src/device/model/settings/device_region.dart';
import 'package:flutter/foundation.dart';

/// Every followed part of the device at once, as `Daemon.state` gives it.
///
/// A part nobody follows is `null` ([ThermalState.unknown] for [thermal]).
/// In a test, build one with the parts the screen needs and give it to
/// `Daemon.debugOverride`:
///
/// ```dart
/// Daemon.instance.debugOverride(
///   const DeviceState(
///     network: DeviceNetwork(
///       kind: NetworkKind.wifi,
///       isOnline: true,
///       isMetered: false,
///     ),
///     app: AppInfo.unknown,
///     hardware: DeviceHardware.unknown,
///   ),
/// );
/// ```
@immutable
final class DeviceState with Parity {
  /// The network the device uses, `null` when [DaemonTopic.network] is not
  /// followed.
  final DeviceNetwork? network;

  /// The battery of the device, `null` when [DaemonTopic.battery] is not
  /// followed.
  final DeviceBattery? battery;

  /// The window of a desktop app, `null` when [DaemonTopic.window] is not
  /// followed and outside desktops.
  final DeviceWindow? window;

  /// The storage of the app, `null` when [DaemonTopic.storage] is not
  /// followed or when the platform could not read it.
  final DeviceStorage? storage;

  /// The sound of a phone: its volume, `null` when [DaemonTopic.audio] is not
  /// followed.
  final DeviceAudio? audio;

  /// The memory of the device, `null` when [DaemonTopic.memory] is not
  /// followed.
  final DeviceMemory? memory;

  /// Whether the user asked apps to use less data, `null` when
  /// [DaemonTopic.dataSaver] is not followed.
  final bool? isDataSaverOn;

  /// The time zone and the units of the system, `null` when
  /// [DaemonTopic.region] is not followed.
  final DeviceRegion? region;

  /// Whether the screen can show HDR content, `null` when [DaemonTopic.hdr]
  /// is not followed.
  final bool? isHdrOn;

  /// The input devices connected, `null` when [DaemonTopic.peripherals] is
  /// not followed.
  final DevicePeripherals? peripherals;

  /// The accessibility settings of the system, `null` when
  /// [DaemonTopic.accessibility] is not followed.
  final DeviceAccessibility? accessibility;

  /// The permissions given and the protection of the phone, `null` when
  /// [DaemonTopic.access] is not followed.
  final DeviceAccess? access;

  /// The processor of the computer, `null` when [DaemonTopic.cpu] is not
  /// followed.
  final DeviceCpu? cpu;

  /// How hot the device is, [ThermalState.unknown] when
  /// [DaemonTopic.thermal] is not followed.
  final ThermalState thermal;

  /// The app: name, id, version. Always present, [AppInfo.unknown] when
  /// the platform could not describe it.
  final AppInfo app;

  /// The device and its operating system. Always present,
  /// [DeviceHardware.unknown] when the platform could not describe it.
  final DeviceHardware hardware;

  /// A state with the given parts, every other part unknown.
  const DeviceState({
    this.network,
    this.battery,
    this.window,
    this.storage,
    this.audio,
    this.memory,
    this.isDataSaverOn,
    this.region,
    this.isHdrOn,
    this.peripherals,
    this.accessibility,
    this.access,
    this.cpu,
    this.thermal = ThermalState.unknown,
    required this.app,
    required this.hardware,
  });

  /// This state with only [topics] kept.
  DeviceState restrictedTo(Set<DaemonTopic> topics) => DeviceState(
    network: topics.contains(DaemonTopic.network) ? network : null,
    battery: topics.contains(DaemonTopic.battery) ? battery : null,
    window: topics.contains(DaemonTopic.window) ? window : null,
    storage: topics.contains(DaemonTopic.storage) ? storage : null,
    audio: topics.contains(DaemonTopic.audio) ? audio : null,
    memory: topics.contains(DaemonTopic.memory) ? memory : null,
    isDataSaverOn: topics.contains(DaemonTopic.dataSaver) ? isDataSaverOn : null,
    region: topics.contains(DaemonTopic.region) ? region : null,
    isHdrOn: topics.contains(DaemonTopic.hdr) ? isHdrOn : null,
    peripherals: topics.contains(DaemonTopic.peripherals) ? peripherals : null,
    accessibility: topics.contains(DaemonTopic.accessibility) ? accessibility : null,
    access: topics.contains(DaemonTopic.access) ? access : null,
    cpu: topics.contains(DaemonTopic.cpu) ? cpu : null,
    thermal: topics.contains(DaemonTopic.thermal) ? thermal : ThermalState.unknown,
    app: app,
    hardware: hardware,
  );

  /// This state completed with the values of [other] where this one has
  /// none.
  DeviceState mergedWith(DeviceState other) => DeviceState(
    network: network ?? other.network,
    battery: battery ?? other.battery,
    window: window ?? other.window,
    storage: storage ?? other.storage,
    audio: audio ?? other.audio,
    memory: memory ?? other.memory,
    isDataSaverOn: isDataSaverOn ?? other.isDataSaverOn,
    region: region ?? other.region,
    isHdrOn: isHdrOn ?? other.isHdrOn,
    peripherals: peripherals ?? other.peripherals,
    accessibility: accessibility ?? other.accessibility,
    access: access ?? other.access,
    cpu: cpu ?? other.cpu,
    thermal: thermal == ThermalState.unknown ? other.thermal : thermal,
    app: app == AppInfo.unknown ? other.app : app,
    hardware: hardware == DeviceHardware.unknown ? other.hardware : hardware,
  );

  /// The topics whose value differs between this state and [other]. App
  /// and hardware count as [DaemonTopic.identity].
  Set<DaemonTopic> changedTopics(DeviceState? other) => {
    if (other?.network != network) DaemonTopic.network,
    if (other?.battery != battery) DaemonTopic.battery,
    if (other?.window != window) DaemonTopic.window,
    if (other?.storage != storage) DaemonTopic.storage,
    if (other?.audio != audio) DaemonTopic.audio,
    if (other?.memory != memory) DaemonTopic.memory,
    if (other?.isDataSaverOn != isDataSaverOn) DaemonTopic.dataSaver,
    if (other?.region != region) DaemonTopic.region,
    if (other?.isHdrOn != isHdrOn) DaemonTopic.hdr,
    if (other?.peripherals != peripherals) DaemonTopic.peripherals,
    if (other?.accessibility != accessibility) DaemonTopic.accessibility,
    if (other?.access != access) DaemonTopic.access,
    if (other?.cpu != cpu) DaemonTopic.cpu,
    if (other?.thermal != thermal) DaemonTopic.thermal,
    if (other?.app != app || other?.hardware != hardware) DaemonTopic.identity,
  };

  @override
  void props(ParityProps props) => props
    ..value(name: 'network', value: network)
    ..value(name: 'battery', value: battery)
    ..value(name: 'window', value: window)
    ..value(name: 'storage', value: storage)
    ..value(name: 'audio', value: audio)
    ..value(name: 'memory', value: memory)
    ..value(name: 'isDataSaverOn', value: isDataSaverOn)
    ..value(name: 'region', value: region)
    ..value(name: 'isHdrOn', value: isHdrOn)
    ..value(name: 'peripherals', value: peripherals)
    ..value(name: 'accessibility', value: accessibility)
    ..value(name: 'access', value: access)
    ..value(name: 'cpu', value: cpu)
    ..value(name: 'thermal', value: thermal)
    ..value(name: 'app', value: app)
    ..value(name: 'hardware', value: hardware);

  @override
  String toString() => 'DeviceState(${changedTopics(null).map((topic) => topic.name).join(', ')})';
}
