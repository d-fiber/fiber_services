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

import 'dart:math';

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A random source that always draws [value].
final class _Fixed implements Random {
  final double value;

  _Fixed(this.value);

  @override
  double nextDouble() => value;

  @override
  bool nextBool() => false;

  @override
  int nextInt(int max) => 0;
}

void main() {
  const policy = RetryPolicy.exponential();

  test('the base wait doubles after each attempt', () {
    // Arrange
    final attempts = [1, 2, 3, 4];

    // Act
    final waits = attempts.map(policy.baseDelayAfter).toList();

    // Assert
    expect(waits, const [
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 20),
      Duration(seconds: 40),
    ]);
  });

  test('the base wait stops at its max, even after many attempts', () {
    // Arrange
    final attempts = [11, 63, 64, 1000];

    // Act
    final waits = attempts.map(policy.baseDelayAfter).toSet();

    // Assert
    expect(waits, {const Duration(hours: 1)});
  });

  test('the jitter takes off at most a fifth of the wait', () {
    // Arrange
    final random = Random(3);

    // Act
    final waits = [
      for (var draw = 0; draw < 10000; draw++)
        policy.delayAfter(attempt: 2, random: random),
    ];

    // Assert
    final shortest = waits.reduce((a, b) => a < b ? a : b);
    final longest = waits.reduce((a, b) => a > b ? a : b);
    expect(shortest, greaterThanOrEqualTo(const Duration(seconds: 8)));
    expect(longest, lessThanOrEqualTo(const Duration(seconds: 10)));
    expect(shortest, lessThan(const Duration(milliseconds: 8100)));
    expect(longest, greaterThan(const Duration(milliseconds: 9900)));
    expect(waits.toSet().length, greaterThan(1000));
  });

  test('the bounds of the jitter are the draws 0 and almost 1', () {
    // Arrange
    final none = _Fixed(0);
    final most = _Fixed(1);

    // Act
    final full = policy.delayAfter(attempt: 1, random: none);
    final shortened = policy.delayAfter(attempt: 1, random: most);

    // Assert
    expect(full, const Duration(seconds: 5));
    expect(shortened, const Duration(seconds: 4));
  });

  test('a policy is valid with attempts and a first wait within its max', () {
    // Arrange
    const valid = [
      RetryPolicy.exponential(),
      RetryPolicy.none(),
      RetryPolicy.exponential(attempts: 1, first: Duration.zero),
    ];
    const invalid = [
      RetryPolicy.exponential(attempts: 0),
      RetryPolicy.exponential(first: Duration.zero),
      RetryPolicy.exponential(first: Duration(seconds: -1)),
      RetryPolicy.exponential(first: Duration(hours: 2)),
    ];

    // Act
    final validity = [...valid, ...invalid].map((policy) => policy.isValid);

    // Assert
    expect(validity, [true, true, true, false, false, false, false]);
  });

  test('two policies of the same values are equal', () {
    // Arrange
    const a = RetryPolicy.exponential(attempts: 3);
    const b = RetryPolicy.exponential(attempts: 3);

    // Act
    final same = a == b && a.hashCode == b.hashCode;

    // Assert
    expect(same, isTrue);
    expect(a, isNot(const RetryPolicy.none()));
    expect('$a', 'RetryPolicy(3 attempts, 0:00:05.000000 to 1:00:00.000000)');
  });
}
