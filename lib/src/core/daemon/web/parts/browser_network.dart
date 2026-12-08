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

import 'dart:async';
import 'dart:js_interop';

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_quality.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_reachability.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_transport.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_event.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_globals.dart';
import 'package:fiber_services/src/core/daemon/web/interop/js_abort_signal.dart';
import 'package:fiber_services/src/core/daemon/web/interop/js_network_information.dart';
import 'package:fiber_services/src/core/daemon/web/interop/js_request_options.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_part.dart';
import 'package:flutter/foundation.dart';

/// The network of the browser: online as soon as the browser has a
/// network, then checked by one small request.
///
/// The check runs when watching starts without a recent verdict, a moment
/// after the network changes, when the tab is shown again after
/// [staleAfter], and when the app asks for it ([revalidate]). It never
/// runs on a timer while online. While it fails, it runs again after
/// [firstRetry], doubling up to [lastRetry], and only while the tab is
/// shown.
///
/// By default the check is a `HEAD` request to `version.json`, next to the
/// app, the one server a page may reach freely; a login page that
/// redirects it reads as captive. A [probeUrl] of another server is loaded
/// without reading the answer, so any answer means online. A unique query
/// parameter keeps a service worker or a cache from answering in place of
/// the network.
@internal
final class BrowserNetwork extends BrowserPart<DeviceNetwork> {
  /// How long the check waits for the server.
  static const Duration probeTimeout = Duration(seconds: 5);

  /// How long the network must be quiet after a change before the check.
  static const Duration changeDelay = Duration(seconds: 1);

  /// How old a verdict may be when the tab is shown again.
  static const Duration staleAfter = Duration(seconds: 30);

  /// The first wait before checking again a network that failed.
  static const Duration firstRetry = Duration(seconds: 1);

  /// The longest wait before checking again a network that failed.
  static const Duration lastRetry = Duration(minutes: 10);
  static final Stopwatch _clock = Stopwatch()..start();
  late final JSFunction _changeListener = _onNetworkChange.toJS;
  late final JSFunction _visibilityListener = _onVisibilityChange.toJS;
  bool _isWatched = false;

  /// What the last check found, `null` before the first one or after the
  /// network changed: the network then counts as online while it has one.
  NetworkReachability? _verdict;
  Duration? _checkedAt;
  Timer? _changeTimer;
  Timer? _retryTimer;
  Duration _retryDelay = firstRetry;

  /// The check running now, which a concurrent check waits for.
  Future<void>? _probing;

  /// The address the check loads, `null` for `version.json`.
  Uri? probeUrl;

  /// The network, telling [onChanged] about each change while watched.
  BrowserNetwork(super.onChanged);

  @override
  DaemonTopic get topic => DaemonTopic.network;

  /// The network as the browser and the last check see it.
  @override
  DeviceNetwork get value {
    final connection = browserNavigator.connection;
    return DeviceNetwork(
      kind: null,
      reachability: _reachability,
      transports: _transportsOf(connection),
      isMetered: _isMeteredOf(connection),
      isConstrained: connection?.saveData,
      quality: _qualityOf(connection),
    );
  }

  @override
  Future<void> refresh() async {
    if (_isFresh) return;
    await _probe();
  }

  @override
  void watch(bool isWatched) {
    if (isWatched == _isWatched) return;
    _isWatched = isWatched;
    if (isWatched) {
      _startWatching();
    } else {
      _stopWatching();
    }
  }

  /// Checks the network now and answers with the verdict.
  Future<DeviceNetwork> revalidate() async {
    await _probe();
    _afterCheck();
    return value;
  }

  /// A request of the app went through: a network the check found
  /// degraded works after all.
  void confirm() {
    if (_verdict != NetworkReachability.degraded) return;
    _verdict = NetworkReachability.online;
    _checkedAt = _clock.elapsed;
    _cancelRetry();
    if (_isWatched) onChanged();
  }

  NetworkReachability get _reachability {
    if (!browserNavigator.onLine) return NetworkReachability.offline;
    return _verdict ?? NetworkReachability.online;
  }

  bool get _isFresh {
    final checkedAt = _checkedAt;
    return _verdict != null &&
        checkedAt != null &&
        _clock.elapsed - checkedAt < staleAfter;
  }

  void _startWatching() {
    for (final event in [BrowserEvent.online, BrowserEvent.offline]) {
      browserWindow.addEventListener(event: event, listener: _changeListener);
    }
    browserNavigator.connection?.addEventListener(
      event: BrowserEvent.change,
      listener: _changeListener,
    );
    browserDocument.addEventListener(
      event: BrowserEvent.visibilityChange,
      listener: _visibilityListener,
    );
    if (!_isFresh) unawaited(_checkAndReport());
  }

  void _stopWatching() {
    for (final event in [BrowserEvent.online, BrowserEvent.offline]) {
      browserWindow.removeEventListener(
        event: event,
        listener: _changeListener,
      );
    }
    browserNavigator.connection?.removeEventListener(
      event: BrowserEvent.change,
      listener: _changeListener,
    );
    browserDocument.removeEventListener(
      event: BrowserEvent.visibilityChange,
      listener: _visibilityListener,
    );
    _changeTimer?.cancel();
    _changeTimer = null;
    _cancelRetry();
  }

  /// Reports the change at once, the old verdict forgotten, then checks
  /// once the network is quiet for [changeDelay].
  void _onNetworkChange(JSAny? _) {
    _verdict = null;
    _checkedAt = null;
    _retryDelay = firstRetry;
    _cancelRetry();
    onChanged();
    _changeTimer?.cancel();
    _changeTimer = Timer(changeDelay, () => unawaited(_checkAndReport()));
  }

  /// Pauses the retries while the tab is hidden, and checks again when it
  /// is shown with an old or failing verdict.
  void _onVisibilityChange(JSAny? _) {
    if (!browserDocument.isVisible) {
      _cancelRetry();
      return;
    }
    if (_isFresh && _verdict == NetworkReachability.online) return;
    unawaited(_checkAndReport());
  }

  Future<void> _checkAndReport() async {
    await _probe();
    if (!_isWatched) return;
    onChanged();
    _afterCheck();
  }

  /// Plans the next check of a failing network, with a growing delay,
  /// while the tab is shown.
  void _afterCheck() {
    _cancelRetry();
    final verdict = _verdict;
    final isFailing =
        verdict == NetworkReachability.degraded ||
        verdict == NetworkReachability.captive;
    if (!isFailing) {
      _retryDelay = firstRetry;
      return;
    }
    if (!_isWatched || !browserDocument.isVisible) return;
    if (!browserNavigator.onLine) return;
    _retryTimer = Timer(_retryDelay, () => unawaited(_checkAndReport()));
    final doubled = _retryDelay * 2;
    _retryDelay = doubled > lastRetry ? lastRetry : doubled;
  }

  void _cancelRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  /// Checks whether the internet answers, sharing one request between
  /// concurrent checks. Without a network, nothing is sent.
  Future<void> _probe() =>
      _probing ??= _runProbe().whenComplete(() => _probing = null);

  Future<void> _runProbe() async {
    if (!browserNavigator.onLine) {
      _verdict = null;
      _checkedAt = null;
      return;
    }
    final custom = probeUrl;
    final target = (custom ?? Uri(path: 'version.json')).replace(
      queryParameters: {
        ...?custom?.queryParameters,
        '_probe': '${DateTime.now().microsecondsSinceEpoch}',
      },
    );
    final signal = JsAbortSignal.after(probeTimeout);
    final options = custom == null
        ? JsRequestOptions.sameOriginProbe(signal)
        : JsRequestOptions.crossOriginProbe(signal);
    try {
      final response = await browserFetch(
        target.toString(),
        options,
      ).toDart.timeout(probeTimeout + const Duration(seconds: 1));
      _verdict = response.type == 'opaqueredirect'
          ? NetworkReachability.captive
          : NetworkReachability.online;
    } on Object {
      _verdict = NetworkReachability.degraded;
    }
    _checkedAt = _clock.elapsed;
  }

  /// The transports the browser names, none where it does not.
  static Set<NetworkTransport> _transportsOf(
    JsNetworkInformation? connection,
  ) => switch (connection?.type) {
    'wifi' => {NetworkTransport.wifi},
    'cellular' => {NetworkTransport.cellular},
    'ethernet' => {NetworkTransport.ethernet},
    'bluetooth' || 'wimax' || 'mixed' || 'other' => {NetworkTransport.other},
    _ => const {},
  };

  /// Whether the connection is billed by the amount of data, as far as the
  /// browser tells: `null` where it names no kind of network (desktops).
  static bool? _isMeteredOf(JsNetworkInformation? connection) {
    if (connection == null) return null;
    if (connection.saveData == true) return true;
    return switch (connection.type) {
      'cellular' => true,
      'wifi' || 'ethernet' => false,
      _ => null,
    };
  }

  /// The estimates of the browser, as a starting point for the quality.
  static NetworkQuality _qualityOf(JsNetworkInformation? connection) {
    final rtt = connection?.rtt;
    final downlink = connection?.downlink;
    final hasRtt = rtt != null && rtt > 0;
    final hasDownlink = downlink != null && downlink > 0;
    if (!hasRtt && !hasDownlink) return NetworkQuality.unknown;
    return NetworkQuality(
      effectiveType: .unknown,
      httpRtt: hasRtt ? Duration(milliseconds: rtt.round()) : null,
      downlinkKbps: hasDownlink ? (downlink * 1000).round() : null,
    );
  }
}
