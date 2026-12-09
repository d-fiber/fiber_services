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

import 'package:fiber_services/src/device/models/network/request_failure.dart';
import 'package:fiber_services/src/device/models/network/request_outcome.dart';

/// Times one request and builds its `RequestOutcome`, whatever the HTTP
/// client.
///
/// Start it when the request leaves, call [markFirstByte] when the answer
/// starts (the headers arrived), then [succeeded] or [failed]. It is what
/// the interceptors of
/// [Reporting the requests of the app](https://docs.page/d-fiber/fiber_flutter/services/service-core#reporting-the-requests-of-the-app)
/// use.
///
/// ```dart
/// final timer = RequestTimer.start(url);
/// final response = await client.send(request);
/// timer.markFirstByte();
/// final body = await response.stream.toBytes();
/// Daemon.instance.network.report(
///   timer.succeeded(bytesReceived: body.length),
/// );
/// ```
final class RequestTimer {
  /// The host of the request.
  final String host;
  final Stopwatch _watch;
  Duration? _firstByte;

  RequestTimer._({required this.host, required this._watch});

  /// A timer of a request to [url], started now.
  factory RequestTimer.start(Uri url) => RequestTimer._(host: url.host, watch: Stopwatch()..start());

  /// Notes that the first byte of the answer arrived now. Only the first
  /// call counts.
  void markFirstByte() => _firstByte ??= _watch.elapsed;

  /// The outcome of the request, which succeeded with [bytesReceived]
  /// bytes of body.
  RequestOutcome succeeded({required int bytesReceived}) => _outcome(bytesReceived: bytesReceived, failure: null);

  /// The outcome of the request, which failed with [failure] after
  /// [bytesReceived] bytes of body.
  RequestOutcome failed({required RequestFailure failure, int bytesReceived = 0}) =>
      _outcome(bytesReceived: bytesReceived, failure: failure);

  RequestOutcome _outcome({required int bytesReceived, required RequestFailure? failure}) => RequestOutcome(
    host: host,
    duration: _watch.elapsed,
    timeToFirstByte: _firstByte,
    bytesReceived: bytesReceived,
    failure: failure,
  );
}
