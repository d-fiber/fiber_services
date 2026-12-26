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

import 'package:fiber_services/src/jobs/background/wake_channel.dart';
import 'package:fiber_services/src/jobs/background/wake_listener.dart';
import 'package:fiber_services/src/jobs/scheduling/jobs_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_diagnostics.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_plan.dart';
import 'package:meta/meta.dart';

/// The scheduler of Android and iOS, which hands the plan to the system
/// side of the plugin, and runs the wakes in the queue of the app while
/// its process lives.
@internal
final class ChannelWakeScheduler implements JobsWakeScheduler {
  /// The scheduler of the plugin.
  const ChannelWakeScheduler();

  @override
  Future<String?> connect({
    required String library,
    required String name,
    WakeDiagnostics diagnostics = const WakeDiagnostics(),
  }) async {
    final problem = await wakeChannel.invokeMethod<String>('setEntryPoint', {
      'library': library,
      'name': name,
      'diagnostics': diagnostics.toMessage(),
    });
    await listenForWakesInApp();
    return problem;
  }

  @override
  Future<void> schedule(WakePlan plan) => wakeChannel.invokeMethod<void>('schedule', plan.toMessage());
}
