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

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

void main() {
  test('a stream gives the result at once, then each change', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final counts = <int>[];
    final subscription = Jobs.pending.count.stream.listen(counts.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();
    await Jobs.enqueue(task: const ScriptedTask(label: 'b'));
    await pumpEventQueue();
    Jobs.resume();
    await Jobs.idle;
    await pumpEventQueue();

    // Assert
    expect(counts, [0, 1, 2, 0]);
  });

  test('a burst of writes gives one result', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final counts = <int>[];
    final subscription = Jobs.pending.count.stream.listen(counts.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    // Act
    await Future.wait([
      for (var index = 0; index < 100; index++)
        Jobs.enqueue(task: ScriptedTask(label: '$index')),
    ]);
    await pumpEventQueue();

    // Assert
    expect(counts, [0, 100]);
  });

  test('a write that leaves the result as it was adds nothing', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final failed = <List<JobInfo>>[];
    final subscription = Jobs.failed.stream.listen(failed.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.enqueue(task: const ScriptedTask(label: 'b'));
    await pumpEventQueue();

    // Assert
    expect(failed, [<JobInfo>[]]);
  });

  test('the stream of a job follows it through its states', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'a', script: (context) => gate.future);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    final states = <JobState?>[];
    final subscription = Jobs.byId(id).stream
        .listen((job) => states.add(job?.state));
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    // Act
    Jobs.resume();
    await pumpEventQueue();
    gate.complete(const JobOutcome.done());
    await Jobs.idle;
    await pumpEventQueue();

    // Assert
    expect(states, [JobState.queued, JobState.running, JobState.done]);
  });

  test('a stream listened to later reads the jobs as they are then', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final stream = Jobs.pending.count.stream;
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));

    // Act
    final first = await stream.first;

    // Assert
    expect(first, 1);
  });

  test('the attempts stream adds each attempt as it ends', () async {
    // Arrange
    final bed = await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async {
        return context.attempt == 1
            ? const JobOutcome.retry(Duration(seconds: 1))
            : const JobOutcome.done();
      },
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    final results = <List<JobAttemptResult>>[];
    final subscription = Jobs.attempts(id).stream.listen(
      (attempts) => results.add([for (final a in attempts) a.result]),
    );
    addTearDown(subscription.cancel);
    await Jobs.idle;
    await pumpEventQueue();

    // Act
    await bed.advance(const Duration(seconds: 1));
    await pumpEventQueue();

    // Assert
    expect(results.last, [JobAttemptResult.retried, JobAttemptResult.done]);
    expect(results.first, isNot(results.last));
  });

  test('the stream of every state stays apart', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'bad',
      script: (context) async => const JobOutcome.fail('No.'),
    );

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'good'));
    await Jobs.enqueue(task: const ScriptedTask(label: 'bad'));
    await Jobs.idle;

    // Assert
    expect(Jobs.ofState(JobState.done).count.value, 1);
    expect(Jobs.done.value.single.state, JobState.done);
    expect(Jobs.failed.value.single.error?.message, 'No.');
    expect(Jobs.running.value, isEmpty);
  });
}
