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

import 'package:fiber_parity/parity.dart';
import 'package:fiber_services/src/core/daemon/model/network/effective_connection_type.dart';
import 'package:flutter/foundation.dart';

/// How fast the network is, estimated from the requests the app reports
/// with `NetworkPart.report` and, until it reports some, from what the
/// system knows of the link.
///
/// The estimate moves only when it changes by more than 10 % or changes
/// [effectiveType], so following it does not wake the app for noise.
///
/// ```dart
/// final quality = Daemon.instance.network.value?.quality;
/// if (quality != null && quality.effectiveType.isSlow) {
///   loadThumbnails();
/// }
/// ```
@immutable
final class NetworkQuality with Parity {
  /// No estimate at all.
  static const NetworkQuality unknown = NetworkQuality(
    effectiveType: EffectiveConnectionType.unknown,
  );

  /// The class of the network, out of [httpRtt] and [downlinkKbps].
  final EffectiveConnectionType effectiveType;

  /// The time between sending a request and receiving its first byte, the
  /// median of recent requests. `null` when unknown.
  final Duration? httpRtt;

  /// The download speed, in kilobits per second, the median of recent
  /// downloads of 32 KB or more. `null` when unknown.
  final int? downlinkKbps;

  /// A quality of class [effectiveType].
  const NetworkQuality({
    required this.effectiveType,
    this.httpRtt,
    this.downlinkKbps,
  });

  /// The quality of a network with [httpRtt] and [downlinkKbps], its class
  /// worked out from them with the thresholds of the browsers.
  ///
  /// ```dart
  /// NetworkQuality.measured(
  ///   httpRtt: const Duration(milliseconds: 300),
  ///   downlinkKbps: 5000,
  /// ).effectiveType; // EffectiveConnectionType.threeG
  /// ```
  factory NetworkQuality.measured({
    required Duration? httpRtt,
    required int? downlinkKbps,
  }) => NetworkQuality(
    effectiveType: classify(httpRtt: httpRtt, downlinkKbps: downlinkKbps),
    httpRtt: httpRtt,
    downlinkKbps: downlinkKbps,
  );

  /// The class of a network with [httpRtt] and [downlinkKbps]: the slowest
  /// class either of them falls in, [EffectiveConnectionType.unknown] when
  /// both are `null`.
  static EffectiveConnectionType classify({
    required Duration? httpRtt,
    required int? downlinkKbps,
  }) {
    if (httpRtt == null && downlinkKbps == null) return .unknown;
    final rtt = httpRtt?.inMilliseconds;
    bool isBelow({required int rttFrom, required int kbpsUpTo}) =>
        (rtt != null && rtt >= rttFrom) ||
        (downlinkKbps != null && downlinkKbps <= kbpsUpTo);
    if (isBelow(rttFrom: 2000, kbpsUpTo: 50)) return .slow2g;
    if (isBelow(rttFrom: 1400, kbpsUpTo: 70)) return .twoG;
    if (isBelow(rttFrom: 270, kbpsUpTo: 700)) return .threeG;
    return .fourG;
  }

  @override
  void props(ParityProps props) => props
    ..value('effectiveType', effectiveType)
    ..value('httpRtt', httpRtt)
    ..value('downlinkKbps', downlinkKbps);
}
