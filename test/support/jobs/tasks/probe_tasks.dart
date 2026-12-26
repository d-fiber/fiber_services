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

import '../turn_probe.dart';

part '../../../gen/jobs/support/jobs/tasks/probe_tasks.g.dart';

/// Keeps the processor busy for [spin], as a task that resizes an image
/// or hashes a file does, on the main isolate.
@Job(name: 'spin')
final class SpinTask extends JobTask {
  /// How long it keeps the processor busy.
  final Duration spin;

  /// A task busy for [spin].
  const SpinTask(this.spin);

  @override
  Future<JobOutcome> run(JobContext context) async {
    startedTasks++;
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsed < spin) {}
    return const JobOutcome.done();
  }
}

/// Waits [step] [steps] times, as a task that sends a file in chunks does.
@Job(name: 'wait')
final class WaitTask extends JobTask {
  /// How long one step waits.
  final Duration step;

  /// How many steps it waits.
  final int steps;

  /// A task that waits [steps] times [step].
  const WaitTask({required this.step, required this.steps});

  @override
  Future<JobOutcome> run(JobContext context) async {
    startedTasks++;
    for (var done = 1; done <= steps; done++) {
      await Future<void>.delayed(step);
      context.progress(done / steps);
    }
    return const JobOutcome.done();
  }
}
