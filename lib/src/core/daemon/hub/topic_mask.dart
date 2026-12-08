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

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:fiber_services/src/core/daemon/model/power/thermal_state.dart';
import 'package:flutter/foundation.dart';

/// A set of topics as an `int`, one bit per topic, so that the hub
/// compares, joins and splits sets without allocating.
///
/// ```dart
/// final mask = maskOf({DaemonTopic.network, DaemonTopic.battery});
/// mask & DaemonTopic.network.bit != 0; // true
/// ```
@internal
extension TopicBit on DaemonTopic {
  /// The bit of this topic in a mask.
  int get bit => 1 << index;
}

/// Every topic set in one mask.
@internal
int get allTopicsMask => (1 << DaemonTopic.values.length) - 1;

/// The mask of [topics].
@internal
int maskOf(Iterable<DaemonTopic> topics) {
  var mask = 0;
  for (final topic in topics) {
    mask |= topic.bit;
  }
  return mask;
}

/// The topics of [mask].
@internal
Set<DaemonTopic> topicsOf(int mask) => {
  for (final topic in DaemonTopic.values)
    if (mask & topic.bit != 0) topic,
};

/// [state] with only the topics of [mask] kept, the app and the hardware
/// always kept.
@internal
DeviceState restrictToMask({required DeviceState state, required int mask}) {
  if (mask & allTopicsMask == allTopicsMask) return state;
  return DeviceState(
    network: mask & DaemonTopic.network.bit != 0 ? state.network : null,
    battery: mask & DaemonTopic.battery.bit != 0 ? state.battery : null,
    window: mask & DaemonTopic.window.bit != 0 ? state.window : null,
    storage: mask & DaemonTopic.storage.bit != 0 ? state.storage : null,
    audio: mask & DaemonTopic.audio.bit != 0 ? state.audio : null,
    memory: mask & DaemonTopic.memory.bit != 0 ? state.memory : null,
    dataSaver: mask & DaemonTopic.dataSaver.bit != 0 ? state.dataSaver : null,
    region: mask & DaemonTopic.region.bit != 0 ? state.region : null,
    hdr: mask & DaemonTopic.hdr.bit != 0 ? state.hdr : null,
    peripherals: mask & DaemonTopic.peripherals.bit != 0
        ? state.peripherals
        : null,
    accessibility: mask & DaemonTopic.accessibility.bit != 0
        ? state.accessibility
        : null,
    access: mask & DaemonTopic.access.bit != 0 ? state.access : null,
    cpu: mask & DaemonTopic.cpu.bit != 0 ? state.cpu : null,
    thermal: mask & DaemonTopic.thermal.bit != 0
        ? state.thermal
        : ThermalState.unknown,
    app: state.app,
    hardware: state.hardware,
  );
}

/// The mask of the topics whose value differs between [previous] and
/// [next], a `null` state having no value at all. The app and the hardware
/// count as [DaemonTopic.identity].
@internal
int changedMask({required DeviceState? previous, required DeviceState? next}) {
  var mask = 0;
  if (previous?.network != next?.network) mask |= DaemonTopic.network.bit;
  if (previous?.battery != next?.battery) mask |= DaemonTopic.battery.bit;
  if (previous?.window != next?.window) mask |= DaemonTopic.window.bit;
  if (previous?.storage != next?.storage) mask |= DaemonTopic.storage.bit;
  if (previous?.audio != next?.audio) mask |= DaemonTopic.audio.bit;
  if (previous?.memory != next?.memory) mask |= DaemonTopic.memory.bit;
  if (previous?.dataSaver != next?.dataSaver) {
    mask |= DaemonTopic.dataSaver.bit;
  }
  if (previous?.region != next?.region) mask |= DaemonTopic.region.bit;
  if (previous?.hdr != next?.hdr) mask |= DaemonTopic.hdr.bit;
  if (previous?.peripherals != next?.peripherals) {
    mask |= DaemonTopic.peripherals.bit;
  }
  if (previous?.accessibility != next?.accessibility) {
    mask |= DaemonTopic.accessibility.bit;
  }
  if (previous?.access != next?.access) mask |= DaemonTopic.access.bit;
  if (previous?.cpu != next?.cpu) mask |= DaemonTopic.cpu.bit;
  if (previous?.thermal != next?.thermal) mask |= DaemonTopic.thermal.bit;
  if (previous?.app != next?.app || previous?.hardware != next?.hardware) {
    mask |= DaemonTopic.identity.bit;
  }
  return mask;
}

/// The mask of the topics [state] holds a value for: a part that is not
/// `null`, a thermal state that is not unknown.
@internal
int presentMask(DeviceState state) {
  var mask = 0;
  if (state.network != null) mask |= DaemonTopic.network.bit;
  if (state.battery != null) mask |= DaemonTopic.battery.bit;
  if (state.window != null) mask |= DaemonTopic.window.bit;
  if (state.storage != null) mask |= DaemonTopic.storage.bit;
  if (state.audio != null) mask |= DaemonTopic.audio.bit;
  if (state.memory != null) mask |= DaemonTopic.memory.bit;
  if (state.dataSaver != null) mask |= DaemonTopic.dataSaver.bit;
  if (state.region != null) mask |= DaemonTopic.region.bit;
  if (state.hdr != null) mask |= DaemonTopic.hdr.bit;
  if (state.peripherals != null) mask |= DaemonTopic.peripherals.bit;
  if (state.accessibility != null) mask |= DaemonTopic.accessibility.bit;
  if (state.access != null) mask |= DaemonTopic.access.bit;
  if (state.cpu != null) mask |= DaemonTopic.cpu.bit;
  if (state.thermal != ThermalState.unknown) mask |= DaemonTopic.thermal.bit;
  return mask;
}
