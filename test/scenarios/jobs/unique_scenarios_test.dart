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
  test('a key held by a queued job gives back that job', () async {
    // Arrange
    await JobsBed.start(paused: true);
    const key = JobKey('upload:1');
    final first = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'b',
        unique: key,
        priority: JobPriority.high,
      ),
    );

    // Assert
    expect(second, first);
    expect(Jobs.pending.count.value, 1);
    expect(Jobs.byId(first).value?.priority, JobPriority.normal);
    Jobs.resume();
    await Jobs.idle;
    expect(Scripts.started, ['a']);
  });

  test('a key held by a running job gives back that job', () async {
    // Arrange
    await JobsBed.start();
    const key = JobKey('upload:1');
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'a', script: (context) => gate.future);
    final first = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );
    await pumpEventQueue();

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );

    // Assert
    expect(second, first);
    gate.complete(const JobOutcome.done());
    await Jobs.idle;
    expect(Scripts.started, ['a']);
  });

  test('a key is free again once its job ended', () async {
    // Arrange
    await JobsBed.start();
    const key = JobKey('upload:1');
    final first = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );
    await Jobs.idle;

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );
    await Jobs.idle;

    // Assert
    expect(second, isNot(first));
    expect(Scripts.started, ['a', 'a']);
    expect(Jobs.byId(first).value?.key, key);
  });

  test('byKey gives the job holding the key, else the last one', () async {
    // Arrange
    await JobsBed.start(paused: true);
    const key = JobKey('sync');
    final first = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );
    Jobs.resume();
    await Jobs.idle;
    final ended = Jobs.byKey(key).value?.id;
    Jobs.pause();

    // Act
    final second = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );

    // Assert
    expect(ended, first);
    expect(Jobs.byKey(key).value?.id, second);
    expect(Jobs.byKey(const JobKey('none')).value, isNull);
  });

  test('a key held again blocks the retry of an older job', () async {
    // Arrange
    await JobsBed.start();
    const key = JobKey('upload:1');
    Scripts.on(
      label: 'a',
      script: (context) async => const JobOutcome.fail('No.'),
    );
    final failed = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', unique: key),
    );
    await Jobs.idle;
    Jobs.pause();
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'b', unique: key),
    );

    // Act
    final retry = Jobs.retry(failed);

    // Assert
    await expectLater(
      retry,
      throwsA(
        isA<JobsException>().having(
          (failure) => failure.code,
          'code',
          JobsErrorCode.keyInUse,
        ),
      ),
    );
  });

  test(
    'the jobs given with a key held by a queued job are waited for',
    () async {
      // Arrange
      await JobsBed.start(paused: true);
      const key = JobKey('upload');
      final upload = await Jobs.enqueue(
        task: const ScriptedTask(label: 'upload', unique: key),
      );
      final before = await Jobs.enqueue(
        task: const ScriptedTask(label: 'before'),
      );

      // Act
      final joined = await Jobs.enqueue(
        task: const ScriptedTask(
          label: 'upload',
          unique: key,
          priority: JobPriority.high,
        ),
        after: [before],
      );
      Jobs.resume();
      await Jobs.idle;

      // Assert
      expect(joined, upload);
      expect(Scripts.started, ['before', 'upload']);
    },
  );
}
