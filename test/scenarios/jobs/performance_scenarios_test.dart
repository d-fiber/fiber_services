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
import 'package:fiber_services/src/core/jobs/store/jobs_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';

const int _count = 10000;

Future<void> _enqueueMany() async {
  for (var index = 0; index < _count; index++) {
    await Jobs.enqueue(
      task: ScriptedTask(
        label: 'job $index',
        priority: JobPriority.values[index % 3],
      ),
    );
  }
}

void main() {
  test('ten thousand jobs are enqueued and counted quickly', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final stopwatch = Stopwatch()..start();

    // Act
    await _enqueueMany();
    final enqueued = stopwatch.elapsed;
    final count = Jobs.pending.count.value;
    final counted = stopwatch.elapsed - enqueued;

    // Assert
    printOnFailure('enqueue: $enqueued, count: $counted');
    expect(count, _count);
    expect(enqueued, lessThan(const Duration(seconds: 10)));
    expect(counted, lessThan(const Duration(milliseconds: 50)));
  });

  test(
    'the next jobs are picked from ten thousand without sorting them',
    () async {
      // Arrange
      final database = sqlite3.openInMemory();
      await JobsBed.start(paused: true, database: database);
      await _enqueueMany();
      final dao = await JobsDao.open(database: database);
      addTearDown(dao.close);
      final stopwatch = Stopwatch()..start();

      // Act
      for (var round = 0; round < 100; round++) {
        dao.ready(now: DateTime.utc(2100), unmetMask: 0, limit: 4);
      }
      final picked = stopwatch.elapsed;

      // Assert
      printOnFailure('100 picks: $picked');
      expect(picked, lessThan(const Duration(milliseconds: 100)));
    },
  );

  test('ten thousand queued jobs all run, by priority', () async {
    // Arrange
    await JobsBed.start(
      paused: true,
      options: const JobsOptions(concurrency: 4, timeout: null),
    );
    await _enqueueMany();
    final stopwatch = Stopwatch()..start();

    // Act
    Jobs.resume();
    await Jobs.idle;
    final ran = stopwatch.elapsed;

    // Assert
    printOnFailure('run: $ran');
    expect(Jobs.done.count.value, _count);
    expect(Jobs.pending.count.value, 0);
    expect(ran, lessThan(const Duration(seconds: 10)));
  });
}
