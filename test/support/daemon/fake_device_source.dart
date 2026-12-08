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
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';

/// An app the fake device reports.
const AppInfo fakeApp = AppInfo(
  name: 'Demo',
  packageName: 'dev.caleb.demo',
  version: '1.0.0',
  buildNumber: '1',
);

/// A network the fake device reports.
const DeviceNetwork fakeEthernet = DeviceNetwork(
  kind: NetworkKind.ethernet,
  isOnline: true,
  isMetered: false,
);

/// A battery at [level] percent, discharging.
DeviceBattery fakeBattery(int level) => DeviceBattery(
  level: level,
  state: BatteryState.discharging,
  isPowerSaving: false,
);

/// A device with every part, the battery at [level] percent.
DeviceState fakeDevice(int level) => DeviceState(
  network: fakeEthernet,
  battery: fakeBattery(level),
  app: fakeApp,
  hardware: DeviceHardware.unknown,
);

/// A device source the test drives: it records what is watched, answers
/// reads from [device] and sends changes with [emit].
final class FakeDeviceSource implements DeviceSource {
  /// Every set of topics asked to [listen], in order.
  final List<Set<DaemonTopic>> listened = [];

  /// Every set of topics asked to [read], in order.
  final List<Set<DaemonTopic>> reads = [];

  /// What a read answers, before the restriction to the topics asked.
  DeviceState? device = fakeDevice(50);
  ValueChanged<DeviceState>? _onChange;

  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    reads.add(topics);
    return device?.restrictedTo(topics);
  }

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    listened.add(topics);
    _onChange = onChange;
  }

  /// Sends [state] as the native code does after a change.
  void emit(DeviceState state) => _onChange?.call(state);
}
