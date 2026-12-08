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
    dartOut: 'lib/gen/bridge/daemon/cpu.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Cpu.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Cpu',
    ),
    cppHeaderOut: 'windows/daemon/bridge/cpu.g.h',
    cppSourceOut: 'windows/daemon/bridge/cpu.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_cpu',
      headerIncludePath: 'cpu.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/cpu.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/cpu.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonCpu',
      headerIncludePath: 'daemon/bridge/cpu.g.h',
    ),
  ),
)
/// The instruction set of the processor.
enum CpuArchitectureMessage {
  /// 64-bit ARM (Apple silicon, Snapdragon X).
  arm64,

  /// 64-bit Intel or AMD.
  x64,

  /// 32-bit Intel or AMD.
  x86,

  /// 32-bit ARM.
  arm,

  /// Anything else.
  other,
}

/// The processor of the computer.
final class CpuMessage {
  /// The number of logical cores.
  int cores;

  /// The name of the processor (`Apple M2 Pro`, `Intel(R) Core(TM)
  /// i7-12700H`), empty when unknown.
  String model;

  /// The architecture of the processor itself, not of the app.
  CpuArchitectureMessage architecture;

  /// How busy all the cores are together, from 0 to 1, measured over at
  /// least one second since the previous sample of the same caller. `null`
  /// until such a window exists (the first read). Sampled every 5 seconds
  /// while listening.
  double? load;

  CpuMessage({
    required this.cores,
    required this.model,
    required this.architecture,
    this.load,
  });
}

/// Called by Dart.
@HostApi()
abstract interface class CpuHostApi {
  /// The current value, read now on the platform thread.
  CpuMessage? read();

  /// Starts reading the load every 5 seconds when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [CpuFlutterApi.changed].
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  CpuMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class CpuFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(CpuMessage value);
}
