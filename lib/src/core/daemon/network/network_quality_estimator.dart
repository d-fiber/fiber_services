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

import 'dart:math' as math;

import 'package:fiber_services/src/core/daemon/model/network/network_quality.dart';
import 'package:fiber_services/src/core/daemon/model/network/network_transport.dart';
import 'package:fiber_services/src/core/daemon/model/network/request_outcome.dart';
import 'package:flutter/foundation.dart';

/// Estimates how fast the network is from the requests of the app, the way
/// the network quality estimator of Chrome does.
///
/// Each request gives a round trip (its time to first byte) and, for a
/// download of [minimumTransferBytes] or more, a throughput. The estimate is
/// the median of the last [capacity] of each, an observation weighing half
/// as much every [halfLife]. Until the first request, it starts from what
/// the system knows of the link, then from typical values of the transport.
///
/// [publish] only moves the estimate it gives when it changes by more than
/// [hysteresis] or changes class, so a listener is not woken for noise.
///
/// ```dart
/// final estimator = NetworkQualityEstimator()
///   ..add(outcome: outcome, now: const Duration(seconds: 1));
/// estimator.publish(
///   prior: NetworkQuality.unknown,
///   transports: {NetworkTransport.wifi},
///   now: const Duration(seconds: 2),
/// );
/// ```
@internal
final class NetworkQualityEstimator {
  /// How many round trips, and how many throughputs, are kept.
  static const int capacity = 64;

  /// How long until an observation weighs half as much.
  static const Duration halfLife = Duration(seconds: 60);

  /// The smallest download that measures the throughput: below it, the
  /// time is mostly the round trip.
  static const int minimumTransferBytes = 32 * 1024;

  /// The change, as a fraction, from which a new estimate is published.
  static const double hysteresis = 0.1;
  final _Observations _roundTrips = _Observations();
  final _Observations _throughputs = _Observations();
  NetworkQuality _published = NetworkQuality.unknown;

  /// Learns from [outcome], seen at [now] on a monotonic clock.
  void add({required RequestOutcome outcome, required Duration now}) {
    final firstByte = outcome.timeToFirstByte;
    if (firstByte != null && firstByte > Duration.zero) {
      _roundTrips.add(value: firstByte.inMicroseconds / 1000, at: now);
    }
    if (outcome.bytesReceived < minimumTransferBytes) return;
    final transfer = outcome.duration - (firstByte ?? Duration.zero);
    if (transfer <= Duration.zero) return;
    _throughputs.add(
      value: outcome.bytesReceived * 8 / (transfer.inMicroseconds / 1000),
      at: now,
    );
  }

  /// The estimate now, from the observations, else from [prior], else
  /// from the typical values of [transports].
  NetworkQuality estimate({
    required NetworkQuality prior,
    required Set<NetworkTransport> transports,
    required Duration now,
  }) {
    final typical = _TypicalLink.of(transports);
    final roundTrip =
        _roundTrips.weightedMedian(now) ??
        _millisecondsOf(prior.httpRtt) ??
        typical?.roundTripMs;
    final throughput =
        _throughputs.weightedMedian(now) ??
        prior.downlinkKbps?.toDouble() ??
        typical?.throughputKbps;
    return NetworkQuality.measured(
      httpRtt: roundTrip == null
          ? null
          : Duration(microseconds: (roundTrip * 1000).round()),
      downlinkKbps: throughput?.round(),
    );
  }

  /// The estimate to show: the last one published, replaced by the
  /// [estimate] now when it moved enough.
  NetworkQuality publish({
    required NetworkQuality prior,
    required Set<NetworkTransport> transports,
    required Duration now,
  }) {
    final next = estimate(prior: prior, transports: transports, now: now);
    if (isNoticeable(from: _published, to: next)) _published = next;
    return _published;
  }

  /// Forgets every observation and estimate, when the network changes.
  void clear() {
    _roundTrips.clear();
    _throughputs.clear();
    _published = NetworkQuality.unknown;
  }

  /// Whether going [from] one estimate [to] another is worth telling: a
  /// new class, or a round trip or a throughput that moved by more than
  /// [hysteresis].
  static bool isNoticeable({
    required NetworkQuality from,
    required NetworkQuality to,
  }) =>
      from.effectiveType != to.effectiveType ||
      _hasMoved(
        from: from.httpRtt?.inMicroseconds,
        to: to.httpRtt?.inMicroseconds,
      ) ||
      _hasMoved(from: from.downlinkKbps, to: to.downlinkKbps);

  static bool _hasMoved({required int? from, required int? to}) {
    if (from == null || to == null) return from != to;
    if (from == 0) return to != 0;
    return (to - from).abs() / from > hysteresis;
  }

  static double? _millisecondsOf(Duration? duration) =>
      duration == null ? null : duration.inMicroseconds / 1000;
}

/// The last observations of one measure, at most
/// [NetworkQualityEstimator.capacity] of them.
final class _Observations {
  final List<double> _values = [];
  final List<Duration> _times = [];

  /// Where the oldest observation is, once the list is full.
  int _oldest = 0;

  /// Keeps [value], seen [at], in place of the oldest one when full.
  void add({required double value, required Duration at}) {
    if (_values.length < NetworkQualityEstimator.capacity) {
      _values.add(value);
      _times.add(at);
      return;
    }
    _values[_oldest] = value;
    _times[_oldest] = at;
    _oldest = (_oldest + 1) % NetworkQualityEstimator.capacity;
  }

  void clear() {
    _values.clear();
    _times.clear();
    _oldest = 0;
  }

  /// The median of the observations, each weighing half as much every
  /// half-life before [now], `null` without any.
  double? weightedMedian(Duration now) {
    if (_values.isEmpty) return null;
    final order = List<int>.generate(_values.length, (index) => index)
      ..sort((a, b) => _values[a].compareTo(_values[b]));
    final halfLife = NetworkQualityEstimator.halfLife.inMicroseconds;
    final weights = [
      for (final index in order)
        math
            .pow(0.5, (now - _times[index]).inMicroseconds / halfLife)
            .toDouble(),
    ];
    final total = weights.fold<double>(0, (sum, weight) => sum + weight);
    var running = 0.0;
    for (var rank = 0; rank < order.length; rank++) {
      running += weights[rank];
      if (running >= total / 2) return _values[order[rank]];
    }
    return _values[order.last];
  }
}

/// The typical round trip and throughput of a transport, as Chrome assumes
/// them before it measured anything.
final class _TypicalLink {
  static const _TypicalLink _wifi = _TypicalLink(
    roundTripMs: 116,
    throughputKbps: 2658,
  );
  static const _TypicalLink _cellular = _TypicalLink(
    roundTripMs: 137,
    throughputKbps: 1708,
  );

  /// The round trip, in milliseconds.
  final double roundTripMs;

  /// The throughput, in kilobits per second.
  final double throughputKbps;

  const _TypicalLink({required this.roundTripMs, required this.throughputKbps});

  /// The typical link of [transports]: Wi-Fi and wired networks alike,
  /// mobile networks as 4G, `null` for any other.
  static _TypicalLink? of(Set<NetworkTransport> transports) {
    if (transports.contains(NetworkTransport.ethernet) ||
        transports.contains(NetworkTransport.wifi)) {
      return _wifi;
    }
    if (transports.contains(NetworkTransport.cellular)) return _cellular;
    return null;
  }
}
