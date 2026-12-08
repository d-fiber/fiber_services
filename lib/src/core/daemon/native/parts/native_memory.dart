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

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/resources/device_memory.dart';
import 'package:fiber_services/src/core/daemon/model/resources/memory_pressure.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/memory.g.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_part.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The memory of the device, read by the native code of the phones and
/// the desktops.
@internal
final class NativeMemory extends NativePart<MemoryMessage, DeviceMemory>
    implements MemoryFlutterApi {
  final MemoryHostApi _host;

  /// The part on [messenger], the default one when `null`, telling
  /// [onChanged] about each value the native code sends.
  NativeMemory({
    required BinaryMessenger? messenger,
    required VoidCallback onChanged,
  }) : _host = MemoryHostApi(binaryMessenger: messenger),
       super(messenger: messenger, onChanged: onChanged);

  @override
  DaemonTopic get topic => .memory;

  @override
  Future<MemoryMessage?> readOnHost() => _host.read();

  @override
  Future<MemoryMessage?> listenOnHost(bool isListening) =>
      _host.listen(isListening);

  @override
  void setUpReceiver(bool isListening) => MemoryFlutterApi.setUp(
    isListening ? this : null,
    binaryMessenger: messenger,
  );

  @override
  DeviceMemory toModel(MemoryMessage message) => DeviceMemory.rounded(
    totalBytes: message.totalBytes,
    availableBytes: message.availableBytes,
    pressure: message.pressure?.asModel,
  );

  @override
  void changed(MemoryMessage value) => receive(value);
}

extension on MemoryPressureMessage {
  /// The [MemoryPressure] this message stands for.
  MemoryPressure get asModel => switch (this) {
    .normal => .normal,
    .warning => .warning,
    .critical => .critical,
  };
}
