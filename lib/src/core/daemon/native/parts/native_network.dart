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
import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_kind.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_quality.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_reachability.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_transport.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/network.g.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_part.dart';
import 'package:fiber_services/src/core/daemon/native/platform_call.dart';
import 'package:fiber_services/src/core/daemon/network/network_control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The network the device uses, read by the native code of the phones
/// and the desktops, which also checks it again on demand.
@internal
final class NativeNetwork extends NativePart<NetworkMessage, DeviceNetwork>
    implements NetworkFlutterApi, NetworkControl {
  /// How long a check of the network may take on the native side.
  static const Duration revalidateTimeout = Duration(seconds: 15);
  final NetworkHostApi _host;

  /// The part on [messenger], the default one when `null`, telling
  /// [onChanged] about each value the native code sends.
  NativeNetwork({
    required BinaryMessenger? messenger,
    required VoidCallback onChanged,
  }) : _host = NetworkHostApi(binaryMessenger: messenger),
       super(messenger: messenger, onChanged: onChanged);

  @override
  DaemonTopic get topic => .network;

  @override
  Future<NetworkMessage?> readOnHost() => _host.read();

  @override
  Future<NetworkMessage?> listenOnHost(bool isListening) =>
      _host.listen(isListening);

  @override
  void setUpReceiver(bool isListening) => NetworkFlutterApi.setUp(
    isListening ? this : null,
    binaryMessenger: messenger,
  );

  @override
  DeviceNetwork toModel(NetworkMessage message) => DeviceNetwork(
    kind: message.kind?.asModel,
    reachability: message.reachability.asModel,
    transports: _transportsOf(message.transports),
    isMetered: message.isMetered,
    isConstrained: message.isConstrained,
    quality: switch (message.linkDownstreamKbps) {
      final kbps? when kbps > 0 => NetworkQuality(
        effectiveType: .unknown,
        downlinkKbps: kbps,
      ),
      _ => NetworkQuality.unknown,
    },
  );

  @override
  void changed(NetworkMessage value) => receive(value);

  @override
  Future<void> setProbeUrl(Uri? url) =>
      guardPlatformCall(() => _host.setProbeUrl(url?.toString()));

  @override
  Future<DeviceNetwork?> revalidate() async {
    final message = await guardPlatformCallWithin(
      call: _host.revalidate,
      timeout: revalidateTimeout,
    );
    if (message == null) return null;
    final network = toModel(message);
    keep(network);
    return network;
  }

  @override
  Future<void> confirm() => guardPlatformCall(_host.confirm);

  /// The transports of the bit mask [mask]: 1 Wi-Fi, 2 cellular,
  /// 4 ethernet, 8 VPN, 16 other.
  static Set<NetworkTransport> _transportsOf(int mask) => {
    if (mask & 1 != 0) NetworkTransport.wifi,
    if (mask & 2 != 0) NetworkTransport.cellular,
    if (mask & 4 != 0) NetworkTransport.ethernet,
    if (mask & 8 != 0) NetworkTransport.vpn,
    if (mask & 16 != 0) NetworkTransport.other,
  };
}

extension on NetworkKindMessage {
  /// The [NetworkKind] this message stands for.
  NetworkKind get asModel => switch (this) {
    .none => .none,
    .wifi => .wifi,
    .cellular => .cellular,
    .ethernet => .ethernet,
    .other => .other,
  };
}

extension on NetworkReachabilityMessage {
  /// The [NetworkReachability] this message stands for.
  NetworkReachability get asModel => switch (this) {
    .offline => .offline,
    .waiting => .waiting,
    .captive => .captive,
    .degraded => .degraded,
    .online => .online,
  };
}
