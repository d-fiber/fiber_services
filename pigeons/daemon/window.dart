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
    dartOut: 'lib/gen/bridge/daemon/window.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Window.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Window',
    ),
    cppHeaderOut: 'windows/daemon/bridge/window.g.h',
    cppSourceOut: 'windows/daemon/bridge/window.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_window',
      headerIncludePath: 'window.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/window.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/window.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonWindow',
      headerIncludePath: 'daemon/bridge/window.g.h',
    ),
  ),
)
/// The window of a desktop app.
final class WindowMessage {
  /// Whether the window is maximized (zoomed on macOS), full screen
  /// excluded.
  bool isMaximized;

  /// Whether the window is in full screen, as the system reports it.
  bool isFullscreen;

  /// Whether the window is minimized.
  bool isMinimized;

  WindowMessage({
    required this.isMaximized,
    required this.isFullscreen,
    required this.isMinimized,
  });
}

@HostApi()
abstract interface class WindowHostApi {
  /// The current value, read now on the platform thread.
  /// `null` on Android and iOS, which have no window, and when the window
  /// is not found yet.
  WindowMessage? read();

  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [WindowFlutterApi.changed]. Does nothing
  /// on Android and iOS.
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  WindowMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class WindowFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(WindowMessage value);
}
