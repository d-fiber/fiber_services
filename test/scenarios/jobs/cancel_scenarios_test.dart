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

Matcher _throwsCode(JobsErrorCode code) => throwsA(
  isA<JobsException>().having((failure) => failure.code, 'code', code),
);

void main() {
  test(
    'a queued job is cancelled at once, with the jobs waiting for it',
    () async {
      // Arrange
      final bed = await JobsBed.start();
      final first = await Jobs.enqueue(
        task: const ScriptedTask(label: 'first', unique: JobKey('first')),
        runAt: bed.clock.now().add(const Duration(hours: 1)),
      );
      final second = await Jobs.enqueue(
        task: const ScriptedTask(label: 'second'),
        after: [first],
      );

      // Act
      final cancelled = await Jobs.cancel(first);
      await bed.advance(const Duration(hours: 2));

      // Assert
      expect(cancelled, isTrue);
      expect(Jobs.byId(first).value?.state, JobState.cancelled);
      expect(Jobs.byId(first).value?.error, isNull);
      expect(Jobs.byId(second).value?.state, JobState.cancelled);
      expect(Jobs.cancelled.count.value, 2);
      expect(Scripts.started, isEmpty);
      expect(bed.clock.pendingTimers, 0);
    },
  );

  test('a running job sees the cancel and ends cancelled', () async {
    // Arrange
    await JobsBed.start();
    final gate = Completer<void>();
    var sawCancel = false;
    Scripts.on(
      label: 'a',
      script: (context) async {
        await context.cancelled;
        sawCancel = context.isCancelled;
        await gate.future;
        return const JobOutcome.done();
      },
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();

    // Act
    final cancelled = await Jobs.cancel(id);
    await pumpEventQueue();
    final stillRunning = Jobs.byId(id).value!.state;
    gate.complete();
    await Jobs.idle;

    // Assert
    expect(cancelled, isTrue);
    expect(sawCancel, isTrue);
    expect(stillRunning, JobState.running);
    expect(Jobs.byId(id).value?.state, JobState.cancelled);
    expect(Jobs.attempts(id).value.single.result, JobAttemptResult.cancelled);
  });

  test('a cancelled running job that throws still ends cancelled', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async {
        await context.cancelled;
        throw StateError('Stopped.');
      },
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();

    // Act
    await Jobs.cancel(id);
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.cancelled);
  });

  test('a finished job is not cancelled', () async {
    // Arrange
    await JobsBed.start();
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Act
    final cancelled = await Jobs.cancel(id);

    // Assert
    expect(cancelled, isFalse);
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('cancelling an unknown job throws', () async {
    // Arrange
    await JobsBed.start();

    // Act
    final cancel = Jobs.cancel(const JobId(404));

    // Assert
    await expectLater(cancel, _throwsCode(JobsErrorCode.jobNotFound));
  });

  test('a cancelled job is retried as new', () async {
    // Arrange
    final bed = await JobsBed.start();
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      runAt: bed.clock.now().add(const Duration(days: 1)),
    );
    await Jobs.cancel(id);

    // Act
    await Jobs.retry(id);
    await Jobs.idle;

    // Assert
    final job = Jobs.byId(id).value!;
    expect(job.state, JobState.done);
    expect(job.attempts, 1);
    expect(job.error, isNull);
  });

  test('a failed job is retried with its attempts counted from 0', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async => const JobOutcome.fail('No.'),
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;
    Scripts.on(label: 'a', script: (context) async => const JobOutcome.done());

    // Act
    await Jobs.retry(id);
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.done);
    expect(Jobs.byId(id).value?.attempts, 1);
    expect(Jobs.attempts(id).value, hasLength(2));
  });

  test('a job that is not failed nor cancelled is not retried', () async {
    // Arrange
    await JobsBed.start();
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Act
    final retry = Jobs.retry(id);

    // Assert
    await expectLater(retry, _throwsCode(JobsErrorCode.notRetryable));
    await expectLater(
      Jobs.retry(const JobId(404)),
      _throwsCode(JobsErrorCode.jobNotFound),
    );
  });
}
