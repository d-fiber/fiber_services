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
    dartOut: 'lib/gen/bridge/daemon/lifecycle.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Lifecycle.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Lifecycle',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Lifecycle.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Lifecycle',
    ),
    cppHeaderOut: 'windows/daemon/bridge/lifecycle.g.h',
    cppSourceOut: 'windows/daemon/bridge/lifecycle.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_lifecycle',
      headerIncludePath: 'lifecycle.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/lifecycle.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/lifecycle.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonLifecycle',
      headerIncludePath: 'daemon/bridge/lifecycle.g.h',
    ),
  ),
)
/// Called by Dart.
@HostApi()
abstract interface class LifecycleHostApi {
  /// Stops every observer a previous Dart isolate started and forgets the
  /// last values sent. Dart calls it once, before its first `listen`, so
  /// that a hot restart does not leave observers running for nobody.
  void reset();
}
