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

import 'package:fiber_services/src/jobs/wake/plan/wake_diagnostics.dart';
import 'package:fiber_services/src/jobs/wake/plan/wake_plan.dart';
import 'package:meta/meta.dart';

/// Where the queue keeps the wakes the system runs for the background
/// jobs: WorkManager on Android, BGTaskScheduler on iOS, nothing on the
/// other platforms, where the jobs run while the app is open.
@internal
abstract interface class JobsWakeScheduler {
  /// Tells the system side which function of the app runs a wake: [name]
  /// in the library [library], such as `package:app/gen/services.g.dart`,
  /// and runs the wakes in the queue of the app while its process lives.
  ///
  /// Completes with what the app misses for the system to wake it, such as
  /// the lines of its setup, or `null` when nothing is missing.
  ///
  /// The wakes keep the logs, the timings and the crashes as [diagnostics]
  /// say.
  Future<String?> connect({
    required String library,
    required String name,
    WakeDiagnostics diagnostics = const WakeDiagnostics(),
  });

  /// Replaces the wakes kept with those of [plan].
  Future<void> schedule(WakePlan plan);
}

/// A scheduler that keeps nothing: the platform runs the jobs only while
/// the app is open.
@internal
final class NoWakeScheduler implements JobsWakeScheduler {
  /// The scheduler of a platform without wakes.
  const NoWakeScheduler();

  @override
  Future<String?> connect({
    required String library,
    required String name,
    WakeDiagnostics diagnostics = const WakeDiagnostics(),
  }) async => null;

  @override
  Future<void> schedule(WakePlan plan) async {}
}
