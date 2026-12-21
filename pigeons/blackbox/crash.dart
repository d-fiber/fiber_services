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
    dartOut: 'lib/gen/bridge/blackbox/crash.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'blackbox',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/blackbox/bridge/Crash.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.blackbox.bridge',
      errorClassName: 'BlackboxBridgeError',
      fileSpecificClassNameComponent: 'Crash',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/blackbox/bridge/Crash.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'BlackboxBridgeError', fileSpecificClassNameComponent: 'Crash'),
    cppHeaderOut: 'windows/blackbox/bridge/crash.g.h',
    cppSourceOut: 'windows/blackbox/bridge/crash.g.cpp',
    cppOptions: CppOptions(namespace: 'blackbox_crash', headerIncludePath: 'crash.g.h'),
    gobjectHeaderOut: 'linux/blackbox/bridge/crash.g.h',
    gobjectSourceOut: 'linux/blackbox/bridge/crash.g.cc',
    gobjectOptions: GObjectOptions(module: 'BlackboxCrash', headerIncludePath: 'blackbox/bridge/crash.g.h'),
  ),
)
/// Called by Dart: the crashes the native side writes as the app dies.
///
/// The native side catches the crashes nothing in Dart can see (an
/// exception of the JVM, an `NSException`, a fatal signal, an unhandled
/// exception of Windows) and appends each, as one JSON line, to a file it
/// opened when the plugin started, with the last device context Dart gave
/// it. The next launch takes the lines.
@HostApi()
abstract interface class CrashHostApi {
  /// The lines written since the last call, and empties the file. `null`
  /// when there are none.
  String? takePending();

  /// Keeps [context], a JSON object, to write with the next crash.
  void keepContext(String context);
}
