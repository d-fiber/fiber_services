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
    dartOut: 'lib/gen/bridge/daemon/network.g.dart',
    dartOptions: DartOptions(),
    dartPackageName: 'daemon',
    kotlinOut: 'android/src/main/kotlin/dev/caleb/daemon/bridge/Network.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'dev.caleb.daemon.bridge',
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Network',
    ),
    swiftOut: 'darwin/fiber_services/Sources/fiber_services/daemon/bridge/Network.g.swift',
    swiftOptions: SwiftOptions(
      errorClassName: 'BridgeError',
      includeErrorClass: false,
      fileSpecificClassNameComponent: 'Network',
    ),
    cppHeaderOut: 'windows/daemon/bridge/network.g.h',
    cppSourceOut: 'windows/daemon/bridge/network.g.cpp',
    cppOptions: CppOptions(
      namespace: 'daemon_network',
      headerIncludePath: 'network.g.h',
    ),
    gobjectHeaderOut: 'linux/daemon/bridge/network.g.h',
    gobjectSourceOut: 'linux/daemon/bridge/network.g.cc',
    gobjectOptions: GObjectOptions(
      module: 'DaemonNetwork',
      headerIncludePath: 'daemon/bridge/network.g.h',
    ),
  ),
)
/// The primary transport of the default network.
enum NetworkKindMessage { none, wifi, cellular, ethernet, other }

/// How far the default network reaches, as the platform judges it.
enum NetworkReachabilityMessage {
  /// No usable network: no link, or the probe failed while the system says
  /// there is no route.
  offline,

  /// A link just came up and the platform has not confirmed it yet. Only
  /// sent while a check is running; most platforms skip it and go straight
  /// to `online` (optimistic model).
  waiting,

  /// A login page stands between the device and the internet.
  captive,

  /// The link is up but the internet does not answer well: the probe failed
  /// or timed out while the system still reports a route.
  degraded,

  /// The internet answers, or the system has a link and nothing proved
  /// otherwise yet.
  online,
}

/// The network the device uses.
final class NetworkMessage {
  /// The primary transport of the default network, `none` without network.
  /// Sent on Android and iOS only, `null` elsewhere.
  NetworkKindMessage? kind;

  /// How far the default network reaches.
  NetworkReachabilityMessage reachability;

  /// Every transport the default network uses, as a bit mask: 1 Wi-Fi,
  /// 2 cellular, 4 ethernet, 8 VPN, 16 other. 0 without network.
  int transports;

  /// Whether the network is billed by the amount of data.
  bool isMetered;

  /// Whether the user or the system asked apps to use less data on this
  /// network, or blocks the app on it: Low Data Mode, Data Saver, a
  /// network blocked for the app.
  bool isConstrained;

  /// The downstream bandwidth the system estimates for the link, in kbps,
  /// `null` when it gives none. Used as a prior of the quality until the app
  /// reports its own requests.
  int? linkDownstreamKbps;

  NetworkMessage({
    this.kind,
    required this.reachability,
    required this.transports,
    required this.isMetered,
    required this.isConstrained,
    this.linkDownstreamKbps,
  });
}

@HostApi()
abstract interface class NetworkHostApi {
  /// The current value, read now on the platform thread, never blocking.
  NetworkMessage read();

  /// Starts the observers when [isListening] is true, stops them when it is
  /// false. Calling it twice with the same value does nothing more. While
  /// listening, each change is sent with [NetworkFlutterApi.changed].
  /// Returns the current value when it starts, `null` when it stops.
  NetworkMessage? listen(bool isListening);

  /// The URL the reachability probe loads, `null` for the platform default.
  /// Set before the first [listen]; a later call applies to the next probe.
  void setProbeUrl(String? url);

  /// The app saw its requests stall: check the network again now and answer
  /// with the verdict. Android reports the network as not working to the
  /// system and answers the current value.
  @async
  NetworkMessage revalidate();

  /// The app saw a request succeed while the platform said `degraded` or
  /// `waiting`: the network works, stop the backoff probes.
  void confirm();
}

/// Called by the native side.
@FlutterApi()
abstract interface class NetworkFlutterApi {
  /// The value changed: [value] is the new one, sent only when it differs
  /// from the last one sent.
  void changed(NetworkMessage value);
}
