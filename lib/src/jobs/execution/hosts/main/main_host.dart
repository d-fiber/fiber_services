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

import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_host.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_order.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_run.dart';
import 'package:fiber_services/src/jobs/execution/hosts/main/main_run.dart';
import 'package:flutter/foundation.dart';

/// Runs the attempts on the main isolate, as async functions next to the
/// screens: where the `@Job` tasks run, and the background ones on
/// the web or with `JobWorkers.none()`.
@internal
final class MainHost implements AttemptHost {
  @override
  final int room;

  /// Where the tasks read their service, `null` for a host whose tasks
  /// read none, as the background tasks.
  final JobServiceLookup? services;

  /// A host that starts up to [room] attempts at a time, the concurrency
  /// of the queue, whose tasks read their service through [services].
  const MainHost({required this.room, this.services});

  @override
  AttemptRun launch({required AttemptOrder order, required ValueChanged<double> onProgress}) =>
      MainRun(order: order, onProgress: onProgress, services: services);

  @override
  void release() {}

  @override
  Future<void> dispose() async {}
}
