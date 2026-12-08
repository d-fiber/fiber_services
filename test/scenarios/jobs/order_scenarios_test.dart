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
  test(
    'the jobs ready together run by priority, then by time, then in order',
    () async {
      // Arrange
      final bed = await JobsBed.start(
        paused: true,
        options: const JobsOptions(concurrency: 1, timeout: null),
      );
      final now = bed.clock.now();
      await Jobs.enqueue(
        task: const ScriptedTask(label: 'low', priority: JobPriority.low),
      );
      await Jobs.enqueue(task: const ScriptedTask(label: 'normal 1'));
      await Jobs.enqueue(
        task: const ScriptedTask(label: 'normal early'),
        runAt: now.subtract(const Duration(minutes: 1)),
      );
      await Jobs.enqueue(task: const ScriptedTask(label: 'normal 2'));
      await Jobs.enqueue(
        task: const ScriptedTask(label: 'high', priority: JobPriority.high),
      );

      // Act
      Jobs.resume();
      await Jobs.idle;

      // Assert
      expect(Scripts.started, [
        'high',
        'normal early',
        'normal 1',
        'normal 2',
        'low',
      ]);
    },
  );

  test('pending lists the jobs in the order they would run', () async {
    // Arrange
    await JobsBed.start(paused: true);

    // Act
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'low', priority: JobPriority.low),
    );
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'high', priority: JobPriority.high),
    );

    // Assert
    expect(Jobs.pending.value.map((job) => job.priority), [
      JobPriority.high,
      JobPriority.low,
    ]);
  });

  test('no more jobs run at once than the concurrency', () async {
    // Arrange
    await JobsBed.start();
    final gates = <Completer<JobOutcome>>[];
    Scripts.on(
      label: 'a',
      script: (context) {
        final gate = Completer<JobOutcome>();
        gates.add(gate);
        return gate.future;
      },
    );
    for (var index = 0; index < 5; index++) {
      await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    }
    await pumpEventQueue();

    // Act
    final atFirst = Jobs.running.count.value;
    gates.first.complete(const JobOutcome.done());
    await pumpEventQueue();
    final afterOne = Jobs.running.count.value;

    // Assert
    expect(atFirst, 2);
    expect(afterOne, 2);
    expect(Scripts.started, hasLength(3));
    expect(Jobs.pending.count.value, 2);
    for (final gate in gates.skip(1)) {
      gate.complete(const JobOutcome.done());
    }
    for (var round = 0; round < 3; round++) {
      await pumpEventQueue();
      for (final gate in gates.where((gate) => !gate.isCompleted)) {
        gate.complete(const JobOutcome.done());
      }
    }
    await Jobs.idle;
    expect(Jobs.done.count.value, 5);
  });

  test('a job due later runs once the clock reaches its time', () async {
    // Arrange
    final bed = await JobsBed.start();
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      runAt: bed.clock.now().add(const Duration(minutes: 10)),
    );
    await Jobs.idle;

    // Act
    await bed.advance(const Duration(minutes: 9, seconds: 59));
    final early = Jobs.byId(id).value!.state;
    await bed.advance(const Duration(seconds: 1));

    // Assert
    expect(early, JobState.queued);
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('a job due in the past runs at once', () async {
    // Arrange
    final bed = await JobsBed.start();

    // Act
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      runAt: bed.clock.now().subtract(const Duration(days: 1)),
    );
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('the queue keeps one timer, for the next job due', () async {
    // Arrange
    final bed = await JobsBed.start();
    final now = bed.clock.now();

    // Act
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      runAt: now.add(const Duration(minutes: 5)),
    );
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'b'),
      runAt: now.add(const Duration(minutes: 1)),
    );
    await Jobs.idle;

    // Assert
    expect(bed.clock.pendingTimers, 1);
    expect(Jobs.hasWakeTimer, isTrue);
    await bed.advance(const Duration(minutes: 1));
    expect(Scripts.started, ['b']);
    expect(bed.clock.pendingTimers, 1);
    await bed.advance(const Duration(minutes: 4));
    expect(Scripts.started, ['b', 'a']);
    expect(bed.clock.pendingTimers, 0);
  });

  test('no timer is kept when no job is due later', () async {
    // Arrange
    final bed = await JobsBed.start();

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    expect(bed.clock.pendingTimers, 0);
    expect(Jobs.hasWakeTimer, isFalse);
  });

  test('a paused queue keeps no timer and starts no job', () async {
    // Arrange
    final bed = await JobsBed.start();
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      runAt: bed.clock.now().add(const Duration(minutes: 1)),
    );
    await Jobs.idle;

    // Act
    Jobs.pause();
    await bed.advance(const Duration(minutes: 2));

    // Assert
    expect(Jobs.isPaused, isTrue);
    expect(bed.clock.pendingTimers, 0);
    expect(Scripts.started, isEmpty);
    Jobs.resume();
    await Jobs.idle;
    expect(Scripts.started, ['a']);
  });

  test('a paused queue still takes new jobs', () async {
    // Arrange
    await JobsBed.start(paused: true);

    // Act
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.queued);
  });
}
