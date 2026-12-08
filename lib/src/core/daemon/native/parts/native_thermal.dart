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
import 'package:fiber_services/src/core/daemon/model/power/thermal_state.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/thermal.g.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_part.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How hot the phone is, read by the native code of Android and iOS.
@internal
final class NativeThermal extends NativePart<ThermalMessage, ThermalState>
    implements ThermalFlutterApi {
  final ThermalHostApi _host;

  /// The part on [messenger], the default one when `null`, telling
  /// [onChanged] about each value the native code sends.
  NativeThermal({
    required BinaryMessenger? messenger,
    required VoidCallback onChanged,
  }) : _host = ThermalHostApi(binaryMessenger: messenger),
       super(messenger: messenger, onChanged: onChanged);

  @override
  DaemonTopic get topic => .thermal;

  @override
  Future<ThermalMessage?> readOnHost() => _host.read();

  @override
  Future<ThermalMessage?> listenOnHost(bool isListening) =>
      _host.listen(isListening);

  @override
  void setUpReceiver(bool isListening) => ThermalFlutterApi.setUp(
    isListening ? this : null,
    binaryMessenger: messenger,
  );

  @override
  ThermalState toModel(ThermalMessage message) => message.state.asModel;

  @override
  void changed(ThermalMessage value) => receive(value);
}

extension on ThermalStateMessage {
  /// The [ThermalState] this message stands for.
  ThermalState get asModel => switch (this) {
    .unknown => .unknown,
    .nominal => .nominal,
    .fair => .fair,
    .serious => .serious,
    .critical => .critical,
  };
}
