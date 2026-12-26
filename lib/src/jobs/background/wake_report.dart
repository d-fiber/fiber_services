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

import 'package:fiber_services/src/jobs/scheduling/wake_plan.dart';
import 'package:meta/meta.dart';

/// What a wake answers to the system side: how it ended, and for a wake
/// that ran, the wakes to keep next.
@internal
@immutable
sealed class WakeReport {
  const WakeReport();

  /// How the wake ended, as the system side reads it.
  String get end;

  /// This report as the system side reads it.
  Map<String, Object?> toMessage() => {'end': end};
}

/// The due jobs ran, or nothing was due: the next wakes are in [plan].
@internal
final class WakeDrained extends WakeReport {
  /// The wakes to keep next.
  final WakePlan plan;

  /// The report of a wake that ran, with [plan] next.
  const WakeDrained(this.plan);

  @override
  String get end => 'drained';

  @override
  Map<String, Object?> toMessage() => {...super.toMessage(), ...plan.toMessage()};
}

/// The app paused its queue: nothing runs until it resumes, and then the
/// app gives the next wakes again.
@internal
final class WakePaused extends WakeReport {
  /// The report of a wake that found the queue paused.
  const WakePaused();

  @override
  String get end => 'paused';
}

/// The database could not be opened, such as before the first unlock
/// after a reboot: the system side tries again later.
@internal
final class WakeUnavailable extends WakeReport {
  /// The report of a wake that could not open the queue.
  const WakeUnavailable();

  @override
  String get end => 'unavailable';
}
