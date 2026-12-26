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
import 'package:fiber_services/src/device/model/network/requests/request_failure.dart';
import 'package:flutter/foundation.dart';

/// What happened to one request of the app, given to
/// `NetworkPart.report` so that the network part learns from real traffic.
///
/// Reporting requests does two things: it estimates the speed of the
/// network (`DeviceNetwork.quality`), and it notices a network that stopped
/// answering long before the system does. The host is only used to skip
/// requests to the device itself (`localhost`); it is never kept nor sent
/// anywhere.
///
/// ```dart
/// final stopwatch = Stopwatch()..start();
/// final response = await client.get(url);
/// Daemon.instance.network.report(
///   RequestOutcome(
///     host: url.host,
///     duration: stopwatch.elapsed,
///     bytesReceived: response.bodyBytes.length,
///     failure: response.statusCode >= 500 ? RequestFailure.httpStatus : null,
///   ),
/// );
/// ```
@immutable
final class RequestOutcome with Parity {
  /// The host the request went to, `api.example.com`.
  final String host;

  /// The whole time of the request, from sending it to the last byte or the
  /// failure.
  final Duration duration;

  /// The time until the first byte of the answer, `null` when the client
  /// does not tell it or no byte came. It measures the round trip.
  final Duration? timeToFirstByte;

  /// The bytes of the body received. A download of 32 KB or more measures
  /// the speed of the network.
  final int bytesReceived;

  /// Why the request failed, `null` when it succeeded.
  final RequestFailure? failure;

  /// The outcome of a request to [host] that took [duration].
  const RequestOutcome({
    required this.host,
    required this.duration,
    this.timeToFirstByte,
    this.bytesReceived = 0,
    this.failure,
  });

  /// Whether the request succeeded.
  bool get isSuccess => failure == null;

  @override
  void props(ParityProps props) => props
    ..value(name: 'host', value: host)
    ..value(name: 'duration', value: duration)
    ..value(name: 'timeToFirstByte', value: timeToFirstByte)
    ..value(name: 'bytesReceived', value: bytesReceived)
    ..value(name: 'failure', value: failure);
}
