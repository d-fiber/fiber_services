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
    dartOut: 'lib/src/core/daemon/native/bridge/access.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Access.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Access',
    ),
    swiftOut:
        'darwin/fiber_services/Sources/fiber_services/Bridge/Access.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Access',
    ),
  ),
)
/// What the app may do on the phone, and how the phone is protected.
/// Nothing here shows a dialog: each value is a status read from the
/// system.
final class AccessMessage {
  /// Whether the app may show notifications:
  /// `NotificationManager.areNotificationsEnabled` on Android, an
  /// authorization status of authorized, provisional or ephemeral on iOS.
  bool notificationsEnabled;

  /// Whether the phone is protected by a PIN, a pattern, a password or a
  /// passcode: `KeyguardManager.isDeviceSecure` on Android,
  /// `LAContext.canEvaluatePolicy(.deviceOwnerAuthentication)` on iOS.
  bool hasPasscode;

  AccessMessage({
    required this.notificationsEnabled,
    required this.hasPasscode,
  });
}

/// Called by Dart.
@HostApi()
abstract interface class AccessHostApi {
  /// The current value. Asynchronous: iOS only gives the notification
  /// settings through a callback, and the platform thread never waits.
  @async
  AccessMessage? read();

  /// Starts reading it again each time the app comes back to the
  /// foreground (and on the change events the system sends) when
  /// [isListening] is true, stops when it is false. Calling it twice with
  /// the same value does nothing more. While listening, each change is sent
  /// with [AccessFlutterApi.changed].
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  AccessMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class AccessFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(AccessMessage value);
}
