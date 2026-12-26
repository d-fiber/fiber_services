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

import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_end.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_order.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_run.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services_chrono/fiber_services_chrono.dart';
import 'package:flutter/foundation.dart';

/// An attempt that runs on the main isolate, started once the engine
/// recorded that it runs.
@internal
final class MainRun implements AttemptRun {
  final JobContext _context;
  @override
  late final Future<AttemptEnd> ended;

  /// Starts [order], whose progress goes to [onProgress] and whose task
  /// reads its service through [services].
  MainRun({required AttemptOrder order, required ValueChanged<double> onProgress, JobServiceLookup? services})
    : _context = JobContext(
        id: order.id,
        attempt: order.attempt,
        idempotencyKey: order.idempotencyKey,
        deadline: order.deadline,
        onProgress: onProgress,
        serviceType: order.serviceType,
        services: services,
      ) {
    ended = Future<AttemptEnd>.microtask(() => _run(task: order.task, name: order.name));
  }

  Future<AttemptEnd> _run({required JobTask task, required JobName name}) async {
    try {
      final outcome = await Chrono.instance.timeRoot(
        member: ChronoMember(service: 'Job', method: name.value),
        origin: CallOrigin.job,
        job: name.value,
        call: () => task.run(_context),
      );
      return AttemptEnd.answered(outcome);
    } on Object catch (error, stackTrace) {
      return AttemptThrew.of(error: error, stackTrace: stackTrace);
    }
  }

  @override
  void cancel() => _context.cancel();

  @override
  bool stop() {
    _context
      ..cancel()
      ..end();
    return false;
  }

  @override
  void close() => _context.end();
}
