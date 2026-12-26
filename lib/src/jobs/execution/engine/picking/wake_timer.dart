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

import 'package:fiber_services/src/jobs/support/clock/jobs_clock.dart';
import 'package:flutter/foundation.dart';

/// The timer set to the next job due, so that a job enqueued for later or
/// waiting for its retry starts on time.
@internal
final class WakeTimer {
  /// Where the time and the timers come from.
  final JobsClock clock;

  /// What runs when the next job is due.
  final VoidCallback onWake;
  Timer? _timer;

  /// A timer of [clock] that calls [onWake] when it fires.
  WakeTimer({required this.clock, required this.onWake});

  /// Whether the timer waits for a job due.
  bool get isActive => _timer?.isActive ?? false;

  /// Sets the timer to fire at [dueAt], seen from [now], in place of the
  /// one set before.
  void setTo({required DateTime dueAt, required DateTime now}) {
    cancel();
    _timer = clock.schedule(
      after: dueAt.difference(now),
      callback: () {
        _timer = null;
        onWake();
      },
    );
  }

  /// Cancels the timer.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}
