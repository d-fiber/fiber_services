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
    dartOut: 'lib/gen/bridge/daemon/power_events.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/PowerEvents.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'PowerEvents',
    ),
    cppHeaderOut: 'windows/daemon/bridge/power_events.g.h',
    cppSourceOut: 'windows/daemon/bridge/power_events.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_power_events',
      headerIncludePath: 'power_events.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/power_events.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/power_events.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonPowerEvents',
      headerIncludePath: 'daemon/bridge/power_events.g.h',
    ),
  ),
)
/// Called by Dart. Waking up is an event, not a value: there is nothing to
/// read, only to listen to.
@HostApi()
abstract interface class PowerEventsHostApi {
  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each event is sent with [PowerEventsFlutterApi].
  void listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class PowerEventsFlutterApi {
  /// The computer woke up from sleep: `NSWorkspace.didWakeNotification` on
  /// macOS, `PBT_APMRESUMEAUTOMATIC` on Windows, `PrepareForSleep(false)`
  /// of logind on Linux.
  void woke();
}
