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

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/gen/bridge/daemon/battery.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Battery.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Battery',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Battery.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Battery',
    ),
    cppHeaderOut: 'windows/daemon/bridge/battery.g.h',
    cppSourceOut: 'windows/daemon/bridge/battery.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_battery',
      headerIncludePath: 'battery.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/battery.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/battery.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonBattery',
      headerIncludePath: 'daemon/bridge/battery.g.h',
    ),
  ),
)
/// The charge state of the battery. `notCharging` is last so that the
/// indexes of the older values do not move.
enum BatteryStateMessage {
  unknown,
  noBattery,
  charging,
  discharging,
  full,

  /// Plugged in but not charging, below full: a charge limit (80 %
  /// optimized charging), a charger too weak, a battery too hot. Android
  /// `BATTERY_STATUS_NOT_CHARGING` while plugged, Windows on AC below 99 %
  /// and not charging, Linux UPower `PendingCharge`, macOS on AC neither
  /// charging nor charged.
  notCharging,
}

/// The battery of the device.
final class BatteryMessage {
  /// The charge, from 0 to 100, `null` when unknown or without battery.
  int? level;

  /// Charging, discharging, full, not charging while plugged, or no
  /// battery at all.
  BatteryStateMessage state;

  /// Whether the power saving mode is on (Low Power Mode, Battery Saver,
  /// power-saver profile).
  bool isPowerSaving;

  BatteryMessage({
    required this.level,
    required this.state,
    required this.isPowerSaving,
  });
}

@HostApi()
abstract interface class BatteryHostApi {
  /// The current value, read now on the platform thread.
  BatteryMessage read();

  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [BatteryFlutterApi.changed].
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  BatteryMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class BatteryFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(BatteryMessage value);
}
