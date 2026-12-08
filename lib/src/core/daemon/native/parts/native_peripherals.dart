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
import 'package:fiber_services/src/core/daemon/model/interaction/device_peripherals.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/peripherals.g.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_part.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The input devices connected to a phone, read by the native code of
/// Android and iOS.
@internal
final class NativePeripherals
    extends NativePart<PeripheralsMessage, DevicePeripherals>
    implements PeripheralsFlutterApi {
  final PeripheralsHostApi _host;

  /// The part on [messenger], the default one when `null`, telling
  /// [onChanged] about each value the native code sends.
  NativePeripherals({
    required BinaryMessenger? messenger,
    required VoidCallback onChanged,
  }) : _host = PeripheralsHostApi(binaryMessenger: messenger),
       super(messenger: messenger, onChanged: onChanged);

  @override
  DaemonTopic get topic => .peripherals;

  @override
  Future<PeripheralsMessage?> readOnHost() => _host.read();

  @override
  Future<PeripheralsMessage?> listenOnHost(bool isListening) =>
      _host.listen(isListening);

  @override
  void setUpReceiver(bool isListening) => PeripheralsFlutterApi.setUp(
    isListening ? this : null,
    binaryMessenger: messenger,
  );

  @override
  DevicePeripherals toModel(PeripheralsMessage message) => DevicePeripherals(
    hasKeyboard: message.hasKeyboard,
    hasMouse: message.hasMouse,
    hasGamepad: message.hasGamepad,
  );

  @override
  void changed(PeripheralsMessage value) => receive(value);
}
