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
    dartOut: 'lib/gen/bridge/daemon/storage.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Storage.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Storage',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Storage.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Storage',
    ),
    cppHeaderOut: 'windows/daemon/bridge/storage.g.h',
    cppSourceOut: 'windows/daemon/bridge/storage.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_storage',
      headerIncludePath: 'storage.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/storage.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/storage.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonStorage',
      headerIncludePath: 'daemon/bridge/storage.g.h',
    ),
  ),
)
/// The storage of the device where the app keeps its files.
final class StorageMessage {
  /// The size of the volume, in bytes.
  int totalBytes;

  /// The space the app can still use, in bytes.
  int freeBytes;

  StorageMessage({required this.totalBytes, required this.freeBytes});
}

@HostApi()
abstract interface class StorageHostApi {
  /// The current value, read now on the platform thread.
  /// `null` when the read failed.
  StorageMessage? read();

  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [StorageFlutterApi.changed]. While
  /// listening, the storage is read again every 60 seconds.
  /// Returns the current value when it starts, as [read] would, `null`
  /// when it stops.
  StorageMessage? listen(bool isListening);
}

/// Called by the native side.
@FlutterApi()
abstract interface class StorageFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(StorageMessage value);
}
