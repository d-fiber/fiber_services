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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';

/// How many attempts a job gets, and how long it waits after each one that
/// fails.
///
/// A job fails now and then for a reason that passes in a few seconds, a
/// phone switching networks most often. Trying again at once would hit
/// the same wall, and trying every few seconds for an hour would drain the
/// battery against a server that is down. So the wait doubles after each
/// failed attempt, from [first] up to [max], until [attempts] attempts
/// ran. Each wait is shortened a little at random, so that jobs that
/// failed together do not all try again in the same second.
///
/// ```dart
/// const policy = RetryPolicy.exponential(
///   first: Duration(seconds: 5),
///   max: Duration(hours: 1),
///   attempts: 10,
/// );
/// // Waits from 4 to 5 seconds after the first attempt, from 8 to 10 after
/// // the second, and from 48 to 60 minutes once the hour is reached.
/// ```
@immutable
final class RetryPolicy with Parity {
  /// The largest share of each wait taken off at random, a fifth.
  static const double jitter = 0.2;

  /// The wait after the first failed attempt.
  final Duration first;

  /// The longest wait between two attempts.
  final Duration max;

  /// How many attempts the job gets in all, the first one included, at
  /// least 1.
  final int attempts;

  /// A policy of [attempts] attempts, whose wait starts at [first] and
  /// doubles after each failed attempt, up to [max].
  ///
  /// `Jobs.enqueue` throws a `JobsException` of code
  /// `JobsErrorCode.invalidOptions` when [attempts] is below 1, [first] is
  /// not positive, or [max] is shorter than [first].
  const RetryPolicy.exponential({
    this.first = const Duration(seconds: 5),
    this.max = const Duration(hours: 1),
    this.attempts = 10,
  });

  /// A policy of one attempt: a job that fails, throws or asks to retry
  /// fails for good.
  const RetryPolicy.none() : first = Duration.zero, max = Duration.zero, attempts = 1;

  /// Whether the policy can be followed: at least one attempt and, with
  /// more than one, a positive [first] no longer than [max].
  bool get isValid => attempts >= 1 && (attempts == 1 || (first > Duration.zero && max >= first));

  /// The wait after the [attempt]th attempt failed, counted from 1, with a
  /// random part drawn from [random].
  ///
  /// ```dart
  /// const RetryPolicy.exponential().delayAfter(attempt: 3, random: Random()); // 16 to 20 s
  /// ```
  Duration delayAfter({required int attempt, required Random random}) {
    final base = baseDelayAfter(attempt);
    final kept = 1 - jitter * random.nextDouble();
    return Duration(microseconds: (base.inMicroseconds * kept).round());
  }

  /// The wait after the [attempt]th attempt failed, counted from 1, before
  /// its random part.
  ///
  /// ```dart
  /// const RetryPolicy.exponential().baseDelayAfter(3); // 20 seconds
  /// ```
  Duration baseDelayAfter(int attempt) {
    final doublings = attempt - 1;
    final ceiling = max.inMicroseconds;
    if (doublings >= 62 || first.inMicroseconds > ceiling >> doublings) {
      return max;
    }
    return Duration(microseconds: first.inMicroseconds << doublings);
  }

  @override
  void props(ParityProps props) => props
    ..value(name: 'first', value: first)
    ..value(name: 'max', value: max)
    ..value(name: 'attempts', value: attempts);

  @override
  String toString() => 'RetryPolicy($attempts attempts, $first to $max)';
}
