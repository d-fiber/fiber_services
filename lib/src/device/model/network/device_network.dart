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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:fiber_services/src/device/model/network/network_kind.dart';
import 'package:fiber_services/src/device/model/network/network_quality.dart';
import 'package:fiber_services/src/device/model/network/network_reachability.dart';
import 'package:fiber_services/src/device/model/network/network_transport.dart';
import 'package:flutter/foundation.dart';

/// The network the device uses: whether the internet answers, what it
/// costs and how fast it is, to decide whether and how much to download.
///
/// ```dart
/// final network = await Daemon.instance.network.read();
/// if (network != null && network.isOnline && network.isMetered != true) {
///   startBackup();
/// }
/// ```
///
/// [reachability] says more than [isOnline]: behind a Wi-Fi login page the
/// network is [NetworkReachability.captive], and when the requests of the
/// app time out it is [NetworkReachability.degraded].
@immutable
final class DeviceNetwork with Parity {
  /// The primary transport of the default network, [NetworkKind.none]
  /// without network.
  ///
  /// Reported on phones only, `null` elsewhere. A VPN reads as the network
  /// under it; [transports] lists the VPN too.
  final NetworkKind? kind;

  /// How far the network reaches: offline, waiting, behind a login page,
  /// degraded or online. Reported everywhere.
  final NetworkReachability reachability;

  /// Every transport the network uses, a VPN included. Empty without
  /// network, and where the platform does not name them (Windows, Linux).
  final Set<NetworkTransport> transports;

  /// Whether the data is billed by the amount used: a mobile network, a
  /// phone shared as a hotspot, a network the user marked as metered.
  ///
  /// Reported on phones and desktops; on the web only by Chromium, as a
  /// hint (a mobile connection or the data saver), `null` elsewhere.
  final bool? isMetered;

  /// Whether the user or the system asked apps to use less data on this
  /// network: Low Data Mode on iOS and macOS, Data Saver on Android and in
  /// Chromium, or a network the system blocks for the app. `null` where the
  /// platform does not tell.
  final bool? isConstrained;

  /// How fast the network is: measured from the requests the app reports,
  /// or estimated from the link until then.
  final NetworkQuality quality;

  /// A Wi-Fi network that reaches the internet and costs nothing by use,
  /// for tests: `Daemon.instance.debugNetwork(DeviceNetwork.testWifi)`.
  @visibleForTesting
  static const DeviceNetwork testWifi = DeviceNetwork(
    kind: NetworkKind.wifi,
    isOnline: true,
    isMetered: false,
    transports: {NetworkTransport.wifi},
  );

  /// A mobile network that reaches the internet and is billed by use, for
  /// tests of what waits for an unmetered network.
  @visibleForTesting
  static const DeviceNetwork testCellular = DeviceNetwork(
    kind: NetworkKind.cellular,
    isOnline: true,
    isMetered: true,
    transports: {NetworkTransport.cellular},
  );

  /// A Wi-Fi network behind a login page, as in a hotel or a station, for
  /// tests of what waits for the internet.
  @visibleForTesting
  static const DeviceNetwork testCaptive = DeviceNetwork(
    kind: NetworkKind.wifi,
    reachability: NetworkReachability.captive,
    isMetered: false,
    transports: {NetworkTransport.wifi},
  );

  /// A network of [kind] that reaches as far as [reachability].
  ///
  /// [isOnline] is a shorthand for tests and overrides: `true` stands for
  /// [NetworkReachability.online], `false` for
  /// [NetworkReachability.offline]. Give one of the two.
  ///
  /// ```dart
  /// const offline = DeviceNetwork(
  ///   kind: NetworkKind.wifi,
  ///   isOnline: false,
  ///   isMetered: false,
  /// );
  /// ```
  const DeviceNetwork({
    required this.kind,
    required this.isMetered,
    NetworkReachability? reachability,
    bool? isOnline,
    this.transports = const {},
    this.isConstrained,
    this.quality = NetworkQuality.unknown,
  }) : assert((reachability == null) != (isOnline == null), 'Give either reachability or isOnline.'),
       reachability = reachability ?? (isOnline == false ? NetworkReachability.offline : NetworkReachability.online);

  /// Whether the internet answers, so that requests can be made: the
  /// [reachability] is [NetworkReachability.online].
  ///
  /// False behind a Wi-Fi login page, on a degraded network and without
  /// network.
  bool get isOnline => reachability == NetworkReachability.online;

  /// Whether a login page stands between the device and the internet.
  bool get isCaptive => reachability == NetworkReachability.captive;

  /// Whether the device uses Wi-Fi.
  bool get isWifi => kind == NetworkKind.wifi || transports.contains(NetworkTransport.wifi);

  /// Whether the device uses a mobile network.
  bool get isCellular => kind == NetworkKind.cellular || transports.contains(NetworkTransport.cellular);

  /// Whether the traffic goes through a VPN.
  bool get isVpn => transports.contains(NetworkTransport.vpn);

  @override
  void props(ParityProps props) => props
    ..value(name: 'kind', value: kind)
    ..value(name: 'reachability', value: reachability)
    ..value(name: 'transports', value: transports)
    ..value(name: 'isMetered', value: isMetered)
    ..value(name: 'isConstrained', value: isConstrained)
    ..value(name: 'quality', value: quality);
}
