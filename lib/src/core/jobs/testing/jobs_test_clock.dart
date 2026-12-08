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

import 'package:fiber_services/src/core/jobs/clock/jobs_clock.dart';
import 'package:flutter/foundation.dart';

/// A clock a test moves by hand, so that retries, jobs due later, timeouts
/// and periodic jobs run without waiting.
///
/// ```dart
/// final clock = JobsTestClock();
/// await startJobsForTest(registry: TestJobs.registry, clock: clock);
///
/// await Jobs.enqueue(task: const Ping(), runAt: clock.now().add(const Duration(minutes: 5)));
/// clock.advance(const Duration(minutes: 5));
/// await Jobs.idle;
/// ```
final class JobsTestClock implements JobsClock {
  DateTime _now;
  final List<_TestTimer> _timers = [];

  /// A clock that starts at [start], the first of January 2026 in UTC when
  /// it is `null`.
  JobsTestClock([DateTime? start])
    : _now = (start ?? DateTime.utc(2026)).toUtc();

  @override
  DateTime now() => _now;

  /// How many timers wait to fire, to check that nothing is left pending.
  int get pendingTimers => _timers.where((timer) => timer.isActive).length;

  @override
  Timer schedule({required VoidCallback callback, required Duration after}) {
    final timer = _TestTimer(callback: callback, dueAt: _now.add(after));
    _timers.add(timer);
    return timer;
  }

  /// Moves the time [by] that long, running on the way everything that
  /// comes due, in order.
  void advance(Duration by) {
    final target = _now.add(by);
    for (;;) {
      _timers.removeWhere((timer) => !timer.isActive);
      final due = _timers
          .where((timer) => !timer.dueAt.isAfter(target))
          .fold<_TestTimer?>(
            null,
            (earliest, timer) =>
                earliest == null || timer.dueAt.isBefore(earliest.dueAt)
                ? timer
                : earliest,
          );
      if (due == null) break;
      if (due.dueAt.isAfter(_now)) {
        _now = due.dueAt;
      }
      due.fire();
    }
    _now = target;
  }
}

/// A timer of [JobsTestClock], fired by [JobsTestClock.advance].
final class _TestTimer implements Timer {
  /// When the timer fires.
  final DateTime dueAt;
  final VoidCallback _callback;
  bool _isActive = true;

  _TestTimer({required this._callback, required this.dueAt});

  @override
  bool get isActive => _isActive;

  @override
  int get tick => _isActive ? 0 : 1;

  @override
  void cancel() => _isActive = false;

  /// Runs the callback, once.
  void fire() {
    if (!_isActive) return;
    _isActive = false;
    _callback();
  }
}
