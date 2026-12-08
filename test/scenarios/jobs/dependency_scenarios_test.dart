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
import '../../support/jobs/periodic_registry.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

Matcher _throwsCode(JobsErrorCode code) => throwsA(
  isA<JobsException>().having((failure) => failure.code, 'code', code),
);

void main() {
  test('a job waits for the jobs of after to be done', () async {
    // Arrange
    await JobsBed.start();
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'first', script: (context) => gate.future);
    final first = await Jobs.enqueue(task: const ScriptedTask(label: 'first'));
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'second'),
      after: [first],
    );
    await pumpEventQueue();
    final waiting = Jobs.byId(second).value!.state;

    // Act
    gate.complete(const JobOutcome.done());
    await Jobs.idle;

    // Assert
    expect(waiting, JobState.queued);
    expect(Scripts.started, ['first', 'second']);
    expect(Jobs.byId(second).value?.state, JobState.done);
  });

  test('a job listed twice in after is waited for once', () async {
    // Arrange
    await JobsBed.start();
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'first', script: (context) => gate.future);
    final first = await Jobs.enqueue(task: const ScriptedTask(label: 'first'));

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'second'),
      after: [first, first],
    );
    await pumpEventQueue();
    final waiting = Jobs.byId(second).value!.state;
    gate.complete(const JobOutcome.done());
    await Jobs.idle;

    // Assert
    expect(waiting, JobState.queued);
    expect(Scripts.started, ['first', 'second']);
    expect(Jobs.byId(second).value?.state, JobState.done);
  });

  test('a job of a higher priority still waits for its dependency', () async {
    // Arrange
    await JobsBed.start(
      paused: true,
      options: const JobsOptions(concurrency: 1, timeout: null),
    );
    final first = await Jobs.enqueue(
      task: const ScriptedTask(label: 'first', priority: JobPriority.low),
    );
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'second', priority: JobPriority.high),
      after: [first],
    );

    // Act
    Jobs.resume();
    await Jobs.idle;

    // Assert
    expect(Scripts.started, ['first', 'second']);
  });

  test(
    'a dependency that fails for good cancels the jobs waiting for it',
    () async {
      // Arrange
      await JobsBed.start();
      final gate = Completer<JobOutcome>();
      Scripts.on(label: 'first', script: (context) => gate.future);
      final first = await Jobs.enqueue(
        task: const ScriptedTask(label: 'first'),
      );
      final second = await Jobs.enqueue(
        task: const ScriptedTask(label: 'second'),
        after: [first],
      );
      final third = await Jobs.enqueue(
        task: const ScriptedTask(label: 'third'),
        after: [second],
      );
      final free = await Jobs.enqueue(task: const ScriptedTask(label: 'free'));
      await pumpEventQueue();

      // Act
      gate.complete(const JobOutcome.fail('No.'));
      await Jobs.idle;

      // Assert
      expect(Jobs.byId(first).value?.state, JobState.failed);
      for (final id in [second, third]) {
        final job = Jobs.byId(id).value!;
        expect(job.state, JobState.cancelled);
        expect(job.error?.kind, JobErrorKind.dependencyFailed);
        expect(
          job.error?.message,
          'Job ${first.value} failed or was cancelled.',
        );
      }
      expect(Jobs.byId(free).value?.state, JobState.done);
      expect(Scripts.started, ['first', 'free']);
    },
  );

  test('a dependency that is retried keeps its dependents waiting', () async {
    // Arrange
    final bed = await JobsBed.start();
    Scripts.on(
      label: 'first',
      script: (context) async {
        return context.attempt == 1
            ? throw StateError('Once.')
            : const JobOutcome.done();
      },
    );
    final first = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'first',
        retry: RetryPolicy.exponential(first: Duration(seconds: 1)),
      ),
    );
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'second'),
      after: [first],
    );
    await Jobs.idle;
    final waiting = Jobs.byId(second).value!.state;

    // Act
    await bed.advance(const Duration(seconds: 1));

    // Assert
    expect(waiting, JobState.queued);
    expect(Jobs.byId(second).value?.state, JobState.done);
  });

  test('a job after a job already done runs at once', () async {
    // Arrange
    await JobsBed.start();
    final first = await Jobs.enqueue(task: const ScriptedTask(label: 'first'));
    await Jobs.idle;

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'second'),
      after: [first],
    );
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(second).value?.state, JobState.done);
  });

  test('a job after a job that already failed is kept cancelled', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'first',
      script: (context) async => const JobOutcome.fail('No.'),
    );
    final first = await Jobs.enqueue(task: const ScriptedTask(label: 'first'));
    await Jobs.idle;

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'second', unique: JobKey('second')),
      after: [first],
    );
    await Jobs.idle;

    // Assert
    final job = Jobs.byId(second).value!;
    expect(job.state, JobState.cancelled);
    expect(job.error?.kind, JobErrorKind.dependencyFailed);
    expect(job.key, const JobKey('second'));
    expect(Jobs.byKey(const JobKey('second')).value?.id, second);
    expect(Scripts.started, ['first']);
  });

  test('after an unknown job is refused', () async {
    // Arrange
    await JobsBed.start();

    // Act
    final enqueue = Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      after: [const JobId(999)],
    );

    // Assert
    await expectLater(enqueue, _throwsCode(JobsErrorCode.jobNotFound));
    expect(Jobs.pending.count.value, 0);
  });

  test('after a periodic job is refused', () async {
    // Arrange
    await JobsBed.start(
      registry: tickingEvery(const Duration(hours: 1)),
      paused: true,
    );
    final periodic = Jobs.byKey(tickKey).value!.id;

    // Act
    final enqueue = Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      after: [periodic],
    );

    // Assert
    await expectLater(enqueue, _throwsCode(JobsErrorCode.invalidOptions));
  });

  test('a dependency loop through a unique key is refused', () async {
    // Arrange
    await JobsBed.start(paused: true);
    const key = JobKey('upload');
    final upload = await Jobs.enqueue(
      task: const ScriptedTask(label: 'upload', unique: key),
    );
    final notify = await Jobs.enqueue(
      task: const ScriptedTask(label: 'notify'),
      after: [upload],
    );

    // Act
    final enqueue = Jobs.enqueue(
      task: const ScriptedTask(label: 'upload', unique: key),
      after: [notify],
    );

    // Assert
    await expectLater(enqueue, _throwsCode(JobsErrorCode.cycle));
    Jobs.resume();
    await Jobs.idle;
    expect(Scripts.started, ['upload', 'notify']);
  });

  test('a job made to wait for itself through its key is refused', () async {
    // Arrange
    await JobsBed.start(paused: true);
    const key = JobKey('self');
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );

    // Act
    final enqueue = Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
      after: [id],
    );

    // Assert
    await expectLater(enqueue, _throwsCode(JobsErrorCode.cycle));
  });

  test('a job waiting for a stopped job cannot be retried before it', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'first',
      script: (context) async => const JobOutcome.fail('No.'),
    );
    final first = await Jobs.enqueue(task: const ScriptedTask(label: 'first'));
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'second'),
      after: [first],
    );
    await Jobs.idle;

    // Act
    final retry = Jobs.retry(second);

    // Assert
    await expectLater(retry, _throwsCode(JobsErrorCode.notRetryable));
    Scripts.on(
      label: 'first',
      script: (context) async => const JobOutcome.done(),
    );
    await Jobs.retry(first);
    await Jobs.retry(second);
    await Jobs.idle;
    expect(Jobs.byId(second).value?.state, JobState.done);
  });
}
