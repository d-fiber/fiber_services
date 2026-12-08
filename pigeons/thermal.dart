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
    dartOut: 'lib/src/core/daemon/native/bridge/thermal.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Thermal.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Thermal',
    ),
    swiftOut:
        'darwin/fiber_services/Sources/fiber_services/Bridge/Thermal.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Thermal',
    ),
  ),
)
/// How hot the device is, as the system rates it.
enum ThermalStateMessage { unknown, nominal, fair, serious, critical }

/// The thermal state, in a class because a Flutter API takes classes.
final class ThermalMessage {
  /// The rating of the system, `unknown` where it does not report one
  /// (Android before 10).
  ThermalStateMessage state;

  /// How close the device is to throttling, from 0 (cool) to 1 (throttling
  /// starts), as Android `PowerManager.getThermalHeadroom(10)` forecasts it
  /// on Android 11 and later. `null` elsewhere, or when the system gives
  /// none (NaN).
  double? headroom;

  ThermalMessage({required this.state, this.headroom});
}

@HostApi()
abstract interface class ThermalHostApi {
  /// The current value, read now on the platform thread.
  ThermalMessage read();

  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [ThermalFlutterApi.changed].
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  ThermalMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class ThermalFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(ThermalMessage value);
}
