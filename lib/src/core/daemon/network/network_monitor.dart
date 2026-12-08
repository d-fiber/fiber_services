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

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_quality.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_reachability.dart';
import 'package:fiber_services/src/core/daemon/model/network/request_failure.dart';
import 'package:fiber_services/src/core/daemon/model/network/request_outcome.dart';
import 'package:fiber_services/src/core/daemon/network/network_control.dart';
import 'package:fiber_services/src/core/daemon/network/network_quality_estimator.dart';
import 'package:fiber_services/src/core/daemon/network/stall_detector.dart';
import 'package:fiber_services/src/core/daemon/report_daemon_error.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';

/// Reads a monotonic clock, as the time elapsed since some fixed moment.
@internal
typedef MonotonicClock = Duration Function();

/// Refines the network of the platform with what the requests of the app
/// tell, on every platform alike.
///
/// It wraps the source of the device and changes only its network: it
/// marks the network degraded when [StallDetector] sees the requests stall
/// (and asks the platform to check again), adds the quality the
/// [NetworkQualityEstimator] measures, and holds a change of reachability
/// back a moment, so that a network that flaps is not reported each time:
/// [offlineDelay] before leaving online, [onlineDelay] before any other
/// change. The first value is never held back, so the app starts with
/// what the platform says.
@internal
final class NetworkMonitor implements DeviceSource {
  /// How long a network must stay worse than online before it is reported.
  static const Duration offlineDelay = Duration(milliseconds: 1500);

  /// How long any other change of reachability waits before it is
  /// reported.
  static const Duration onlineDelay = Duration(milliseconds: 500);

  /// The shortest time between two checks the stalls ask for.
  static const Duration revalidateInterval = Duration(seconds: 30);

  /// The shortest time between two confirmations sent to the platform.
  static const Duration confirmInterval = Duration(seconds: 30);

  /// How long a check of the platform may take.
  static const Duration revalidateTimeout = Duration(seconds: 15);
  final DeviceSource _source;
  final NetworkControl _control;
  final MonotonicClock _clock;
  final NetworkQualityEstimator _estimator = NetworkQualityEstimator();
  final StallDetector _stalls = StallDetector();
  ValueChanged<DeviceState>? _onChange;
  bool _isWatched = false;
  bool _isDisposed = false;

  /// The last state the source pushed, before the network is refined.
  DeviceState? _upstream;

  /// The last network the platform reported.
  DeviceNetwork? _platform;

  /// The network the listeners last got.
  DeviceNetwork? _shown;

  /// A network whose reachability waits for [_debounce].
  DeviceNetwork? _pending;
  Timer? _debounce;
  Duration? _lastRevalidate;
  Duration? _lastConfirm;
  bool _isRevalidating = false;
  Uri? _probeUrl;

  /// A monitor of the network of [_source], asking [_control] for checks,
  /// timed by [clock] (a stopwatch started now when `null`).
  NetworkMonitor({
    required this._source,
    required this._control,
    MonotonicClock? clock,
  }) : _clock = clock ?? _stopwatchClock();

  /// The address of the check of the platform, `null` for its default.
  Uri? get probeUrl => _probeUrl;

  set probeUrl(Uri? url) {
    if (url == _probeUrl) return;
    _probeUrl = url;
    unawaited(_guard(() => _control.setProbeUrl(url)));
  }

  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    final state = await _source.read(topics);
    final platform = state?.network;
    if (state == null || platform == null) return state;
    if (!_isWatched) _notePlatform(platform);
    return _withNetwork(state: state, network: _refine(platform));
  }

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) {
    _onChange = onChange;
    final isWatched = topics.contains(DaemonTopic.network);
    if (_isWatched && !isWatched) _forgetShown();
    _isWatched = isWatched;
    return _source.listen(topics: topics, onChange: _onUpstream);
  }

  /// Learns from [outcome]: its speed, and whether the requests stall.
  void report(RequestOutcome outcome) {
    if (_isDisposed || _isOnDevice(outcome.host)) return;
    final now = _clock();
    _estimator.add(outcome: outcome, now: now);
    final wasStalled = _stalls.isStalled;
    _stalls.add(outcome);
    if (_stalls.isStalled && !wasStalled) unawaited(_revalidate());
    if (outcome.isSuccess || outcome.failure == RequestFailure.httpStatus) {
      _confirm(now);
    }
    _republish();
  }

  /// Forgets what the requests taught, for the tests.
  void debugReset() {
    _estimator.clear();
    _stalls.clear();
    _platform = null;
    _forgetShown();
    _lastRevalidate = null;
    _lastConfirm = null;
  }

  /// Stops the timers. The monitor does nothing afterwards.
  void dispose() {
    _isDisposed = true;
    _forgetShown();
  }

  void _onUpstream(DeviceState state) {
    _upstream = state;
    final platform = state.network;
    if (!_isWatched || platform == null || _isDisposed) {
      _onChange?.call(state);
      return;
    }
    _notePlatform(platform);
    _onChange?.call(_withNetwork(state: state, network: _offer(platform)));
  }

  /// Keeps [platform] as the last network of the platform. A new transport
  /// is a new network: what the requests taught is forgotten. A platform
  /// that turns online again clears the stalls.
  void _notePlatform(DeviceNetwork platform) {
    final previous = _platform;
    _platform = platform;
    if (previous == null) return;
    if (previous.kind != platform.kind ||
        !setEquals(previous.transports, platform.transports)) {
      _estimator.clear();
      _stalls.clear();
    } else if (platform.isOnline && !previous.isOnline) {
      _stalls.clear();
    }
  }

  /// Sends the refined network again after the stalls or the quality
  /// changed, when it is watched.
  void _republish() {
    final upstream = _upstream;
    final platform = _platform;
    if (!_isWatched || upstream == null || platform == null) return;
    _onChange?.call(_withNetwork(state: upstream, network: _offer(platform)));
  }

  /// The network to show now for [platform]: refined, and the previous one
  /// while a change of reachability waits.
  DeviceNetwork _offer(DeviceNetwork platform) {
    final candidate = _refine(platform);
    final shown = _shown;
    if (shown == null || candidate.reachability == shown.reachability) {
      _cancelPending();
      _shown = candidate;
      return candidate;
    }
    final pending = _pending;
    _pending = candidate;
    if (pending == null || pending.reachability != candidate.reachability) {
      _debounce?.cancel();
      _debounce = Timer(
        shown.isOnline ? offlineDelay : onlineDelay,
        _flushPending,
      );
    }
    return shown;
  }

  void _flushPending() {
    _debounce = null;
    _pending = null;
    final platform = _platform;
    final upstream = _upstream;
    if (platform == null || upstream == null || _isDisposed) return;
    final network = _refine(platform);
    _shown = network;
    _onChange?.call(_withNetwork(state: upstream, network: network));
  }

  void _cancelPending() {
    _debounce?.cancel();
    _debounce = null;
    _pending = null;
  }

  void _forgetShown() {
    _cancelPending();
    _shown = null;
    _upstream = null;
  }

  /// [platform] marked degraded while the requests stall, with the quality
  /// measured.
  DeviceNetwork _refine(DeviceNetwork platform) {
    final reachability =
        platform.reachability == NetworkReachability.online && _stalls.isStalled
        ? NetworkReachability.degraded
        : platform.reachability;
    final quality = reachability == NetworkReachability.offline
        ? NetworkQuality.unknown
        : _estimator.publish(
            prior: platform.quality,
            transports: platform.transports,
            now: _clock(),
          );
    if (reachability == platform.reachability && quality == platform.quality) {
      return platform;
    }
    return DeviceNetwork(
      kind: platform.kind,
      reachability: reachability,
      transports: platform.transports,
      isMetered: platform.isMetered,
      isConstrained: platform.isConstrained,
      quality: quality,
    );
  }

  /// Asks the platform to check the network, at most once every
  /// [revalidateInterval]. A check that says online clears the stalls.
  Future<void> _revalidate() async {
    final now = _clock();
    final last = _lastRevalidate;
    if (_isRevalidating) return;
    if (last != null && now - last < revalidateInterval) return;
    _lastRevalidate = now;
    _isRevalidating = true;
    try {
      final verdict = await _control.revalidate().timeout(revalidateTimeout);
      if (verdict != null && verdict.isOnline) _stalls.clear();
    } on Object catch (error, stack) {
      reportDaemonError(
        error: error,
        stack: stack,
        context: 'while checking the network again',
      );
    } finally {
      _isRevalidating = false;
    }
    if (!_isDisposed) _republish();
  }

  /// Tells the platform a request went through while it doubts the
  /// network, at most once every [confirmInterval].
  void _confirm(Duration now) {
    final reachability = _platform?.reachability;
    if (reachability != NetworkReachability.degraded &&
        reachability != NetworkReachability.waiting) {
      return;
    }
    final last = _lastConfirm;
    if (last != null && now - last < confirmInterval) return;
    _lastConfirm = now;
    unawaited(_guard(_control.confirm));
  }

  static Future<void> _guard(Future<void> Function() call) async {
    try {
      await call();
    } on Object catch (error, stack) {
      reportDaemonError(
        error: error,
        stack: stack,
        context: 'while talking to the network checks of the platform',
      );
    }
  }

  /// [state] with [network] in place of its own.
  static DeviceState _withNetwork({
    required DeviceState state,
    required DeviceNetwork network,
  }) {
    if (identical(state.network, network)) return state;
    return DeviceState(
      network: network,
      app: state.app,
      hardware: state.hardware,
    ).mergedWith(state);
  }

  /// Whether [host] is the device itself, whose requests say nothing about
  /// the network.
  static bool _isOnDevice(String host) {
    final name = host.toLowerCase();
    return name == 'localhost' ||
        name == '::1' ||
        name == '[::1]' ||
        name == '0.0.0.0' ||
        name.startsWith('127.') ||
        name.endsWith('.localhost');
  }

  static MonotonicClock _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}
