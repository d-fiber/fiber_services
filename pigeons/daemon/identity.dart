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
    dartOut: 'lib/gen/bridge/daemon/identity.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Identity.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      fileSpecificClassNameComponent: 'Identity',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Identity.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      fileSpecificClassNameComponent: 'Identity',
    ),
    cppHeaderOut: 'windows/daemon/bridge/identity.g.h',
    cppSourceOut: 'windows/daemon/bridge/identity.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_identity',
      headerIncludePath: 'identity.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/identity.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/identity.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonIdentity',
      headerIncludePath: 'daemon/bridge/identity.g.h',
    ),
  ),
)
/// The app itself, as installed.
final class AppMessage {
  /// The name shown to the user.
  String name;

  /// The id of the app: application id on Android, bundle id on iOS and
  /// macOS, executable name on Windows and Linux.
  String packageName;

  /// The version shown to the user (`1.2.3`, the part before `+` in
  /// pubspec.yaml).
  String version;

  /// The build number (the part after `+` in pubspec.yaml), empty when
  /// unknown.
  String buildNumber;

  /// Whether the app runs in a sandbox: App Sandbox on macOS, an
  /// AppContainer on Windows, Flatpak or a strict Snap on Linux. `null`
  /// on Android and iOS, where every app is sandboxed.
  bool? isSandboxed;

  /// Whether the app runs as administrator (Windows) or root (macOS,
  /// Linux). `null` on Android and iOS.
  bool? isElevated;

  AppMessage({
    required this.name,
    required this.packageName,
    required this.version,
    required this.buildNumber,
    this.isSandboxed,
    this.isElevated,
  });
}

/// The hardware and the operating system.
final class HardwareMessage {
  /// The maker of the device (`Samsung`, `Apple`, `Dell Inc.`), `null` when
  /// unknown.
  String? manufacturer;

  /// The model id (`SM-S928B`, `iPhone15,2`, `MacBookPro18,3`, `XPS 15
  /// 9520`), `null` when unknown.
  String? model;

  /// The name of the operating system (`Android`, `iOS`, `macOS`,
  /// `Windows`, the distribution name on Linux).
  String osName;

  /// The version of the operating system (`14`, `17.5`, `14.5`,
  /// `10.0.22631`, `24.04`).
  String osVersion;

  /// Whether the phone can give haptic feedback:
  /// `Vibrator.hasVibrator` on Android,
  /// `CHHapticEngine.capabilitiesForHardware().supportsHaptics` on iOS.
  /// `null` on macOS, Windows and Linux.
  bool? hasHaptics;

  HardwareMessage({
    this.manufacturer,
    this.model,
    required this.osName,
    required this.osVersion,
    this.hasHaptics,
  });
}

/// The app and the device, which do not change while the app runs.
final class IdentityMessage {
  /// The app.
  AppMessage app;

  /// The device and its system.
  HardwareMessage hardware;

  IdentityMessage({required this.app, required this.hardware});
}

/// Called by Dart. The identity is read once: it has no observer, so no
/// listen and no Flutter API.
@HostApi()
abstract interface class IdentityHostApi {
  /// The app and the device, read once and cached on the native side.
  IdentityMessage read();
}
