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
import 'package:fiber_services/src/device/network/stall_detector.dart';
import 'package:flutter_test/flutter_test.dart';

RequestOutcome _outcome(RequestFailure? failure) =>
    RequestOutcome(host: 'api.example.com', duration: const Duration(seconds: 1), failure: failure);

void main() {
  test('three timeouts in a row stall the network', () {
    // Arrange
    final stalls = StallDetector();

    // Act
    stalls
      ..add(_outcome(RequestFailure.timeout))
      ..add(_outcome(RequestFailure.dns));
    final isStalledAfterTwo = stalls.isStalled;
    stalls.add(_outcome(RequestFailure.reset));

    // Assert
    expect(isStalledAfterTwo, isFalse);
    expect(stalls.isStalled, isTrue);
  });

  test('an answer, even an error status, clears the stall', () {
    // Arrange
    final stalls = StallDetector();
    for (var index = 0; index < 3; index++) {
      stalls.add(_outcome(RequestFailure.timeout));
    }

    // Act
    stalls.add(_outcome(RequestFailure.httpStatus));

    // Assert
    expect(stalls.isStalled, isFalse);
  });

  test('a refused or failed secure connection counts neither way', () {
    // Arrange
    final stalls = StallDetector()
      ..add(_outcome(RequestFailure.timeout))
      ..add(_outcome(RequestFailure.timeout));

    // Act
    stalls
      ..add(_outcome(RequestFailure.connect))
      ..add(_outcome(RequestFailure.tls))
      ..add(_outcome(RequestFailure.timeout));

    // Assert
    expect(stalls.isStalled, isTrue);
  });

  test('the failures of the HTTP clients are recognized', () {
    // Arrange
    final errors = [
      'TimeoutException after 0:00:10.000000',
      "SocketException: Failed host lookup: 'api.example.com'",
      'HandshakeException: Handshake error in client',
      'SocketException: Connection reset by peer',
      'SocketException: Connection refused',
      'FormatException: Unexpected character',
    ];

    // Act
    final failures = errors.map(RequestFailure.of).toList();

    // Assert
    expect(failures, [
      RequestFailure.timeout,
      RequestFailure.dns,
      RequestFailure.tls,
      RequestFailure.reset,
      RequestFailure.connect,
      null,
    ]);
  });

  test('a request timer measures its request', () async {
    // Arrange
    final timer = RequestTimer.start(Uri.parse('https://api.example.com/a'));

    // Act
    timer.markFirstByte();
    final outcome = timer.succeeded(bytesReceived: 10);

    // Assert
    expect(outcome.host, 'api.example.com');
    expect(outcome.isSuccess, isTrue);
    expect(outcome.bytesReceived, 10);
    expect(outcome.timeToFirstByte, isNotNull);
    expect(outcome.duration, greaterThanOrEqualTo(outcome.timeToFirstByte!));
  });
}
