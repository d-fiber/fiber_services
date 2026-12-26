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
import 'package:flutter/foundation.dart';

/// The app itself, as installed: name, id, version.
@immutable
final class AppInfo with Parity {
  /// An app the platform could not describe: every field empty.
  static const AppInfo unknown = AppInfo(name: '', packageName: '', version: '', buildNumber: '');

  /// The name shown to the user.
  final String name;

  /// The id of the app: application id on Android, bundle id on iOS and
  /// macOS, executable name on Windows and Linux, package name on the web.
  final String packageName;

  /// The version shown to the user, the part before `+` in pubspec.yaml
  /// (`1.2.3`).
  final String version;

  /// The build number, the part after `+` in pubspec.yaml (`45`), empty
  /// when unknown.
  final String buildNumber;

  /// Whether the app runs in a sandbox: App Sandbox on macOS, an
  /// AppContainer on Windows, Flatpak or a strict Snap on Linux. `null` on
  /// Android, iOS and the web, where every app is sandboxed.
  final bool? isSandboxed;

  /// Whether the app runs as administrator (Windows) or root (macOS,
  /// Linux). `null` on Android, iOS and the web.
  final bool? isElevated;

  /// The app [name], at [version].
  const AppInfo({
    required this.name,
    required this.packageName,
    required this.version,
    required this.buildNumber,
    this.isSandboxed,
    this.isElevated,
  });

  /// `version+buildNumber`, or [version] alone without build number.
  String get fullVersion => buildNumber.isEmpty ? version : '$version+$buildNumber';

  @override
  void props(ParityProps props) => props
    ..value(name: 'name', value: name)
    ..value(name: 'packageName', value: packageName)
    ..value(name: 'version', value: version)
    ..value(name: 'buildNumber', value: buildNumber)
    ..value(name: 'isSandboxed', value: isSandboxed)
    ..value(name: 'isElevated', value: isElevated);
}
