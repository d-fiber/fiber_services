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
import 'package:fiber_services/testing.dart';
import 'package:flutter/foundation.dart';

import '../../support/jobs/frame_probe.dart';
import '../../support/jobs/tasks/background_tasks.dart';
import '../../support/jobs/tasks/jobs.g.dart';
import '../../support/jobs/tasks/probe_tasks.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

const int _count = 10000;

Future<void> _start({
  required WidgetTester tester,
  required JobsOptions options,
}) async {
  await tester.runAsync(
    () => startJobsForTest(
      registry: TestJobs.registry,
      options: options,
      paused: true,
    ),
  );
  addTearDown(() async {
    await tester.runAsync(Jobs.dispose);
    Scripts.reset();
  });
}

Future<FrameReport> _watch(WidgetTester tester) async {
  final report = await tester.runAsync(() async {
    final probe = FrameProbe()..start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    Jobs.resume();
    await Jobs.idle;
    return probe.stop();
  });
  return report!;
}

void main() {
  testWidgets('ten thousand ready jobs let the frames through', (tester) async {
    // Arrange
    await _start(
      tester: tester,
      options: const JobsOptions(concurrency: 4, timeout: null),
    );
    await tester.runAsync(() async {
      for (var index = 0; index < _count; index++) {
        await Jobs.enqueue(task: ScriptedTask(label: 'job $index'));
      }
    });
    final watch = Stopwatch()..start();

    // Act
    final report = await _watch(tester);

    // Assert
    debugPrint(
      '10k ready jobs: $report, ran in ${watch.elapsedMilliseconds} ms, '
      '${watch.elapsedMicroseconds / _count} us per job',
    );
    expect(Jobs.done.count.value, _count);
    expect(report.worst, lessThan(FrameReport.budget * 2));
  });

  testWidgets(
    'short jobs that each take a millisecond let the frames through',
    (tester) async {
      // Arrange
      await _start(
        tester: tester,
        options: const JobsOptions(concurrency: 4, timeout: null),
      );
      await tester.runAsync(() async {
        for (var index = 0; index < 400; index++) {
          await Jobs.enqueue(
            task: const SpinTask(Duration(microseconds: 1200)),
          );
        }
      });

      // Act
      final report = await _watch(tester);

      // Assert
      debugPrint('400 jobs of 1.2 ms: $report');
      expect(Jobs.done.count.value, 400);
      expect(report.worst, lessThan(FrameReport.budget * 2));
    },
  );

  testWidgets('jobs that wait on input and output never hold a frame', (
    tester,
  ) async {
    // Arrange
    await _start(
      tester: tester,
      options: const JobsOptions(concurrency: 4, timeout: null),
    );
    await tester.runAsync(() async {
      for (var index = 0; index < 40; index++) {
        await Jobs.enqueue(
          task: const WaitTask(step: Duration(milliseconds: 5), steps: 10),
        );
      }
    });

    // Act
    final report = await _watch(tester);

    // Assert
    debugPrint('40 I/O jobs: $report');
    expect(Jobs.done.count.value, 40);
    expect(report.worst, lessThan(FrameReport.budget));
  });

  testWidgets('a task busy for 200 ms in a worker keeps every frame', (
    tester,
  ) async {
    // Arrange
    await _start(tester: tester, options: const JobsOptions(timeout: null));
    await tester.runAsync(
      () => Jobs.enqueue(
        task: const BackgroundSpinTask(Duration(milliseconds: 200)),
      ),
    );

    // Act
    final report = await _watch(tester);

    // Assert
    debugPrint('200 ms CPU job in a worker: $report');
    expect(Jobs.done.count.value, 1);
    expect(report.dropped, 0);
  });

  testWidgets('a task busy for 200 ms on the main isolate holds the frames', (
    tester,
  ) async {
    // Arrange
    await _start(tester: tester, options: const JobsOptions(timeout: null));
    await tester.runAsync(
      () => Jobs.enqueue(task: const SpinTask(Duration(milliseconds: 200))),
    );

    // Act
    final report = await _watch(tester);

    // Assert
    debugPrint('200 ms CPU job on the main isolate: $report');
    expect(Jobs.done.count.value, 1);
    expect(report.worst, greaterThan(const Duration(milliseconds: 150)));
  });
}
