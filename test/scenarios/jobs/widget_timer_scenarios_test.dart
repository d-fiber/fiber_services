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

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';

import '../../support/jobs/tasks/jobs.g.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

void main() {
  tearDown(Scripts.reset);

  testWidgets('a job due later leaves no timer once the queue is disposed', (
    tester,
  ) async {
    // Arrange
    await tester.runAsync(() => startJobsForTest(registry: TestJobs.registry));
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'later'),
      runAt: clock.now().add(const Duration(hours: 1)),
    );
    await tester.pump();
    final hadTimer = Jobs.hasWakeTimer;

    // Act
    await tester.runAsync(Jobs.dispose);

    // Assert
    expect(hadTimer, isTrue);
    expect(Jobs.hasWakeTimer, isFalse);
  });

  testWidgets('a job due later runs once the fake time of the test passes', (
    tester,
  ) async {
    // Arrange
    await tester.runAsync(() => startJobsForTest(registry: TestJobs.registry));
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'later'),
      runAt: clock.now().add(const Duration(minutes: 1)),
    );
    await tester.pump();

    // Act
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();

    // Assert
    expect(Scripts.started, ['later']);
    expect(Jobs.byId(id).value?.state, JobState.done);
    expect(Jobs.hasWakeTimer, isFalse);
    await tester.runAsync(Jobs.dispose);
  });

  test('fake_async moves the retries of the real clock', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await startJobsForTest(registry: TestJobs.registry);
    addTearDown(Jobs.dispose);
    await Jobs.idle;
    fakeAsync((async) {
      // Arrange
      Scripts.on(
        label: 'a',
        script: (context) async {
          return context.attempt == 1
              ? const JobOutcome.retry(Duration(seconds: 30))
              : const JobOutcome.done();
        },
      );
      late JobId id;
      Jobs.enqueue(task: const ScriptedTask(label: 'a'))
          .then((value) => id = value);
      async.flushMicrotasks();
      final waiting = Jobs.byId(id).value!;

      // Act
      async
        ..elapse(const Duration(seconds: 30))
        ..flushMicrotasks();

      // Assert
      expect(waiting.state, JobState.queued);
      expect(waiting.attempts, 1);
      expect(Jobs.byId(id).value?.state, JobState.done);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
