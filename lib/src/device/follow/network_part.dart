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

import 'package:fiber_services/src/device/follow/daemon_part.dart';
import 'package:fiber_services/src/device/models/daemon_topic.dart';
import 'package:fiber_services/src/device/models/device_family.dart';
import 'package:fiber_services/src/device/models/network/device_network.dart';
import 'package:fiber_services/src/device/models/network/request_outcome.dart';
import 'package:fiber_services/src/device/network/network_monitor.dart';
import 'package:flutter/foundation.dart';

/// The network part of the device, which also learns from the requests of
/// the app.
///
/// Besides `value`, `stream` and `read()`, it takes the outcome of each
/// request the app makes with [report]: the network then measures its
/// speed (`DeviceNetwork.quality`) and notices, after three requests in a
/// row time out or cannot reach their server, that it no longer answers
/// even though the system still says online.
///
/// ```dart
/// final network = Daemon.instance.network;
/// network.stream.listen((network) => showBanner(network.reachability));
/// network.report(
///   RequestOutcome(host: 'api.example.com', duration: elapsed),
/// );
/// ```
final class NetworkPart extends DaemonPart<DeviceNetwork> {
  final NetworkMonitor _monitor;

  /// The network of the device, refined by [_monitor].
  @internal
  NetworkPart({required super.hub, required this._monitor})
    : super(topic: DaemonTopic.network, select: (state) => state.network, families: DeviceFamily.all);

  /// The address the platform loads to check that the internet answers,
  /// `null` for the default of the platform.
  ///
  /// iOS, macOS, Windows, Linux and the web check the network with one
  /// small request when it changes, when the app comes back to the
  /// foreground after 30 seconds or more, and when the requests of the app
  /// stall; Android trusts the check of the system. By default the request
  /// goes to the check server of the platform vendor (or, on the web, to
  /// `version.json` next to the app), which then sees the address of the
  /// device. Set your own server to keep that request within your own
  /// infrastructure; it must answer `204` or an empty `200`:
  ///
  /// ```dart
  /// Daemon.instance.network.probeUrl = Uri.parse(
  ///   'https://api.example.com/generate_204',
  /// );
  /// ```
  Uri? get probeUrl => _monitor.probeUrl;

  set probeUrl(Uri? url) => _monitor.probeUrl = url;

  /// Tells the network what happened to one request of the app.
  ///
  /// Report every request the app makes, from one place such as an
  /// interceptor of the HTTP client, as
  /// [Reporting the requests of the app](https://docs.page/d-fiber/fiber_flutter/services/service-core#reporting-the-requests-of-the-app)
  /// shows for `dio` and `package:http`. It costs a few microseconds and sends nothing
  /// anywhere: the host is only used to skip requests to the device itself.
  ///
  /// ```dart
  /// final timer = RequestTimer.start(url);
  /// final response = await client.get(url);
  /// Daemon.instance.network.report(
  ///   timer.succeeded(bytesReceived: response.bodyBytes.length),
  /// );
  /// ```
  void report(RequestOutcome outcome) => _monitor.report(outcome);
}
