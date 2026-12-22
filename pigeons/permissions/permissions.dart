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
    dartOut: 'lib/gen/bridge/permissions/permissions.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'permissions',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/permissions/bridge/Permissions.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.permissions.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Permissions',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/permissions/bridge/Permissions.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Permissions',
    ),
  ),
)
/// The status of a permission, as the native code maps the one of the
/// system.
enum PermissionStatusMessage {
  granted,
  limited,
  provisional,
  denied,
  permanentlyDenied,
  restricted,
  notDetermined,
  unavailable,
}

/// The state of one permission.
final class PermissionStateMessage {
  /// The kind, the name of a `PermissionKind`, such as `camera`.
  String kind;

  /// Its status.
  PermissionStatusMessage status;

  /// Whether the app should explain before it asks: never asked, or denied
  /// once on Android.
  bool isRationaleNeeded;

  /// Whether a precise location is granted; false for another kind.
  bool isPrecise;

  /// Whether a location is granted always; false for another kind.
  bool isAlways;

  /// Whether the calendar is granted for writing only.
  bool isWriteOnly;

  /// Whether the native files of the app hold what the last request
  /// needed: the key of `Info.plist`, the entry of the manifest.
  bool isSetUp;

  PermissionStateMessage({
    required this.kind,
    required this.status,
    required this.isRationaleNeeded,
    required this.isPrecise,
    required this.isAlways,
    required this.isWriteOnly,
    required this.isSetUp,
  });
}

/// One request, with its options.
final class PermissionRequestMessage {
  /// The kind asked for.
  String kind;

  /// Whether a precise location is asked.
  bool isPrecise;

  /// Whether a location is asked always.
  bool isAlways;

  /// Whether the calendar is asked for writing only.
  bool isWriteOnly;

  /// Whether notifications are asked quietly.
  bool isProvisional;

  /// The Bluetooth uses asked: `scan`, `connect`, `advertise`.
  List<String> uses;

  PermissionRequestMessage({
    required this.kind,
    required this.isPrecise,
    required this.isAlways,
    required this.isWriteOnly,
    required this.isProvisional,
    required this.uses,
  });
}

@HostApi()
abstract interface class PermissionsHostApi {
  /// The state of [kind] now, without asking the user.
  @async
  PermissionStateMessage read(String kind);

  /// Asks the user, and answers once the dialog or the settings page is
  /// closed.
  @async
  PermissionStateMessage request(PermissionRequestMessage request);

  /// Shows the picker that adds items to a limited access.
  @async
  PermissionStateMessage selectMore(String kind);

  /// Opens the settings of [kind], or of the app when null.
  @async
  bool openSettings(String? kind);

  /// Reads [kinds] again each time the app comes back to the foreground,
  /// and sends those that changed with [PermissionsFlutterApi.changed].
  void follow(List<String> kinds);
}

@FlutterApi()
abstract interface class PermissionsFlutterApi {
  /// The states that changed without a request.
  void changed(List<PermissionStateMessage> states);
}
