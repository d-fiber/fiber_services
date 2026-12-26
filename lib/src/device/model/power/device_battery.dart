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
import 'package:fiber_services/src/device/model/power/battery_state.dart';
import 'package:flutter/foundation.dart';

/// The battery of the device, on phones and desktops, to postpone heavy
/// work when it runs low.
///
/// ```dart
/// final battery = await Daemon.instance.battery.read();
/// if (battery != null && battery.isLow) {
///   postponeUpload();
/// }
/// ```
@immutable
final class DeviceBattery with Parity {
  /// The charge level from which the battery is low, in percent.
  static const int lowLevel = 20;

  /// The charge, from 0 to 100, `null` when unknown or without battery.
  final int? level;

  /// Charging, discharging, full, plugged in without charging, or no
  /// battery.
  final BatteryState state;

  /// Whether the power saving mode is on: Low Power Mode on iOS and macOS,
  /// Battery Saver on Android and Windows, the power-saver profile on
  /// Linux.
  final bool isPowerSaving;

  /// A battery in [state].
  const DeviceBattery({required this.level, required this.state, required this.isPowerSaving});

  /// Whether the device has a battery.
  bool get isBatteryPresent => state != BatteryState.noBattery && state != BatteryState.unknown;

  /// Whether the device is plugged in: charging, full, or held below full
  /// by the system.
  bool get isPluggedIn =>
      state == BatteryState.charging || state == BatteryState.full || state == BatteryState.notCharging;

  /// Whether the device is on battery with at most [lowLevel] percent left.
  bool get isLow => state == BatteryState.discharging && (level ?? 100) <= lowLevel;

  @override
  void props(ParityProps props) => props
    ..value(name: 'level', value: level)
    ..value(name: 'state', value: state)
    ..value(name: 'isPowerSaving', value: isPowerSaving);
}
