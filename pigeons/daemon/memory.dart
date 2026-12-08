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
    dartOut: 'lib/gen/bridge/daemon/memory.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Memory.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Memory',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Memory.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Memory',
    ),
    cppHeaderOut: 'windows/daemon/bridge/memory.g.h',
    cppSourceOut: 'windows/daemon/bridge/memory.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_memory',
      headerIncludePath: 'memory.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/memory.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/memory.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonMemory',
      headerIncludePath: 'daemon/bridge/memory.g.h',
    ),
  ),
)
/// How hard the system is pressed for memory, as the system itself signals
/// it to apps.
enum MemoryPressureMessage {
  /// No signal, or the last one was lifted.
  normal,

  /// The system asked apps to free what they can: a memory warning on iOS,
  /// `DISPATCH_MEMORYPRESSURE_WARN` on macOS, `TRIM_MEMORY_RUNNING_LOW` on
  /// Android before 14, a low memory notification on Windows, `some` PSI
  /// stall above 10 % on Linux.
  warning,

  /// The system is about to stop apps: `DISPATCH_MEMORYPRESSURE_CRITICAL`,
  /// `TRIM_MEMORY_RUNNING_CRITICAL` or `onLowMemory`, `full` PSI stall
  /// above 5 % on Linux.
  critical,
}

/// The memory of the device.
final class MemoryMessage {
  /// The physical memory, in bytes.
  int totalBytes;

  /// The memory the system can still give, in bytes: `ullAvailPhys` on
  /// Windows, `MemAvailable` on Linux, the free and inactive pages on
  /// macOS, what the app can still use before the system stops it on iOS
  /// (`os_proc_available_memory`, `null` on the simulator), and the margin
  /// left before the system starts stopping apps on Android (`availMem`
  /// minus `threshold`).
  int? availableBytes;

  /// The last pressure signal of the system, `null` where it sends none.
  MemoryPressureMessage? pressure;

  MemoryMessage({required this.totalBytes, this.availableBytes, this.pressure});
}

@HostApi()
abstract interface class MemoryHostApi {
  /// The current value, read now on the platform thread.
  /// `null` when the read failed.
  MemoryMessage? read();

  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [MemoryFlutterApi.changed]. Where the system
  /// sends no event, the memory is read again every 30 seconds.
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  MemoryMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class MemoryFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(MemoryMessage value);
}
