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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/network/network_quality_estimator.dart';
import 'package:flutter_test/flutter_test.dart';

RequestOutcome _request({
  required int firstByteMs,
  int totalMs = 0,
  int bytes = 0,
}) => RequestOutcome(
  host: 'api.example.com',
  duration: Duration(milliseconds: totalMs == 0 ? firstByteMs : totalMs),
  timeToFirstByte: Duration(milliseconds: firstByteMs),
  bytesReceived: bytes,
);

NetworkQuality _estimate(
  NetworkQualityEstimator estimator, {
  Set<NetworkTransport> transports = const {},
  NetworkQuality prior = NetworkQuality.unknown,
  Duration now = Duration.zero,
}) => estimator.estimate(prior: prior, transports: transports, now: now);

void main() {
  group('the class of a connection', () {
    test('follows the thresholds of Chrome', () {
      // Arrange
      EffectiveConnectionType classOf({int? rtt, int? kbps}) =>
          NetworkQuality.classify(
            httpRtt: rtt == null ? null : Duration(milliseconds: rtt),
            downlinkKbps: kbps,
          );

      // Act
      final classes = [
        classOf(),
        classOf(rtt: 2000),
        classOf(kbps: 50),
        classOf(rtt: 1400),
        classOf(kbps: 70),
        classOf(rtt: 270),
        classOf(kbps: 700),
        classOf(rtt: 269, kbps: 701),
        classOf(rtt: 100),
      ];

      // Assert
      expect(classes, [
        EffectiveConnectionType.unknown,
        EffectiveConnectionType.slow2g,
        EffectiveConnectionType.slow2g,
        EffectiveConnectionType.twoG,
        EffectiveConnectionType.twoG,
        EffectiveConnectionType.threeG,
        EffectiveConnectionType.threeG,
        EffectiveConnectionType.fourG,
        EffectiveConnectionType.fourG,
      ]);
    });
  });

  test('without any request, starts from the link the system reports', () {
    // Arrange
    final estimator = NetworkQualityEstimator();
    const prior = NetworkQuality(
      effectiveType: EffectiveConnectionType.unknown,
      downlinkKbps: 400,
    );

    // Act
    final quality = _estimate(estimator, prior: prior);

    // Assert
    expect(quality.downlinkKbps, 400);
    expect(quality.effectiveType, EffectiveConnectionType.threeG);
  });

  test('without any request nor link, starts from the typical values of the '
      'transport', () {
    // Arrange
    final estimator = NetworkQualityEstimator();

    // Act
    final wifi = _estimate(estimator, transports: {NetworkTransport.wifi});
    final cellular = _estimate(
      estimator,
      transports: {NetworkTransport.cellular},
    );
    final other = _estimate(estimator, transports: {NetworkTransport.vpn});

    // Assert
    expect(wifi.httpRtt, const Duration(milliseconds: 116));
    expect(wifi.downlinkKbps, 2658);
    expect(cellular.httpRtt, const Duration(milliseconds: 137));
    expect(cellular.downlinkKbps, 1708);
    expect(other, NetworkQuality.unknown);
  });

  test('the round trip is the median of the times to first byte', () {
    // Arrange
    final estimator = NetworkQualityEstimator();

    // Act
    for (final ms in [100, 300, 200, 5000, 150]) {
      estimator.add(
        outcome: _request(firstByteMs: ms),
        now: Duration.zero,
      );
    }

    // Assert
    expect(_estimate(estimator).httpRtt, const Duration(milliseconds: 200));
  });

  test('a download below 32 KB does not measure the throughput', () {
    // Arrange
    final estimator = NetworkQualityEstimator();

    // Act
    estimator.add(
      outcome: _request(firstByteMs: 100, totalMs: 200, bytes: 32 * 1024 - 1),
      now: Duration.zero,
    );

    // Assert
    expect(_estimate(estimator).downlinkKbps, isNull);
  });

  test('a download of 32 KB or more measures the throughput after the first '
      'byte', () {
    // Arrange
    final estimator = NetworkQualityEstimator();

    // Act
    estimator.add(
      outcome: _request(firstByteMs: 100, totalMs: 1100, bytes: 125000),
      now: Duration.zero,
    );

    // Assert
    expect(_estimate(estimator).downlinkKbps, 1000);
  });

  test('an old observation weighs less than a recent one', () {
    // Arrange
    final estimator = NetworkQualityEstimator()
      ..add(outcome: _request(firstByteMs: 2000), now: Duration.zero)
      ..add(outcome: _request(firstByteMs: 2000), now: Duration.zero)
      ..add(
        outcome: _request(firstByteMs: 100),
        now: const Duration(minutes: 5),
      );

    final fresh = NetworkQualityEstimator()
      ..add(outcome: _request(firstByteMs: 2000), now: Duration.zero)
      ..add(outcome: _request(firstByteMs: 2000), now: Duration.zero)
      ..add(outcome: _request(firstByteMs: 100), now: Duration.zero);

    // Act
    final aged = _estimate(estimator, now: const Duration(minutes: 5));
    final same = _estimate(fresh);

    // Assert
    expect(aged.httpRtt, const Duration(milliseconds: 100));
    expect(same.httpRtt, const Duration(milliseconds: 2000));
  });

  test('keeps only the last 64 observations', () {
    // Arrange
    final estimator = NetworkQualityEstimator();

    // Act
    for (var index = 0; index < 64; index++) {
      estimator.add(outcome: _request(firstByteMs: 3000), now: Duration.zero);
    }
    for (var index = 0; index < 64; index++) {
      estimator.add(outcome: _request(firstByteMs: 50), now: Duration.zero);
    }

    // Assert
    expect(_estimate(estimator).httpRtt, const Duration(milliseconds: 50));
  });

  test('publishes a change of 10 % or less only when the class changes', () {
    // Arrange
    final estimator = NetworkQualityEstimator()
      ..add(outcome: _request(firstByteMs: 100), now: Duration.zero);
    NetworkQuality publish() => estimator.publish(
      prior: NetworkQuality.unknown,
      transports: const {},
      now: Duration.zero,
    );
    final first = publish();

    // Act
    estimator
      ..clear()
      ..add(outcome: _request(firstByteMs: 108), now: Duration.zero);
    final small = estimator.estimate(
      prior: NetworkQuality.unknown,
      transports: const {},
      now: Duration.zero,
    );
    final afterSmall = NetworkQualityEstimator.isNoticeable(
      from: first,
      to: small,
    );
    final afterLarge = NetworkQualityEstimator.isNoticeable(
      from: first,
      to: NetworkQuality.measured(
        httpRtt: const Duration(milliseconds: 120),
        downlinkKbps: null,
      ),
    );
    final acrossClasses = NetworkQualityEstimator.isNoticeable(
      from: NetworkQuality.measured(
        httpRtt: const Duration(milliseconds: 265),
        downlinkKbps: null,
      ),
      to: NetworkQuality.measured(
        httpRtt: const Duration(milliseconds: 275),
        downlinkKbps: null,
      ),
    );

    // Assert
    expect(first.httpRtt, const Duration(milliseconds: 100));
    expect(afterSmall, isFalse);
    expect(afterLarge, isTrue);
    expect(acrossClasses, isTrue);
  });

  test('publish keeps the last estimate while it moves by 10 % or less', () {
    // Arrange
    final estimator = NetworkQualityEstimator();
    NetworkQuality publish() => estimator.publish(
      prior: NetworkQuality.unknown,
      transports: const {},
      now: Duration.zero,
    );
    estimator.add(outcome: _request(firstByteMs: 100), now: Duration.zero);
    publish();

    // Act
    estimator
      ..add(outcome: _request(firstByteMs: 105), now: Duration.zero)
      ..add(outcome: _request(firstByteMs: 105), now: Duration.zero);
    final quality = publish();

    // Assert
    expect(quality.httpRtt, const Duration(milliseconds: 100));
  });
}
