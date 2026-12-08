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
import 'package:fiber_services/src/core/jobs/store/jobs_dao.dart';
import 'package:fiber_services/testing.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/jobs.g.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

Matcher _throwsCode(JobsErrorCode code) => throwsA(
  isA<JobsException>().having((failure) => failure.code, 'code', code),
);

/// The tables of [database], held open across two starts of the queue, as
/// the file of the app is across two launches.
Future<JobsDao> _holdTables(CommonDatabase database) async {
  final dao = await JobsDao.open(database: database, keys: MemoryKeyStore());
  addTearDown(dao.close);
  return dao;
}

/// What a launch killed during the attempt of [id] leaves: the job still
/// running, its attempt counted and never ended.
void _killDuringAttempt({required JobsDao dao, required JobId id}) {
  final row = dao.find(id);
  if (row == null) throw StateError('No job ${id.value} to kill.');
  dao.startAttempt(row: row, now: row.createdAt);
}

void main() {
  test('every call before the queue starts throws notInitialized', () async {
    // Arrange
    TestWidgetsFlutterBinding.ensureInitialized();

    // Act
    final enqueue = Jobs.enqueue(task: const ScriptedTask(label: 'a'));

    // Assert
    await expectLater(enqueue, _throwsCode(JobsErrorCode.notInitialized));
    expect(() => Jobs.pending.value, _throwsCode(JobsErrorCode.notInitialized));
    expect(Jobs.pause, _throwsCode(JobsErrorCode.notInitialized));
    expect(Jobs.isInitialized.value, isFalse);
    await Jobs.dispose();
  });

  test('a second initialize gives the future of the first', () async {
    // Arrange
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(Jobs.dispose);

    // Act
    final first = startJobsForTest(registry: TestJobs.registry);
    final second = startJobsForTest(registry: TestJobs.registry);
    await first;

    // Assert
    expect(identical(first, second), isTrue);
    expect(Jobs.isInitialized.value, isTrue);
  });

  test('a job enqueued while the queue starts waits for it', () async {
    // Arrange
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(Jobs.dispose);
    final starting = startJobsForTest(registry: TestJobs.registry);

    // Act
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await starting;
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test(
    'options out of their bounds are refused, and a later start works',
    () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      addTearDown(Jobs.dispose);
      const invalid = [
        JobsOptions(concurrency: 0),
        JobsOptions(retry: RetryPolicy.exponential(attempts: 0)),
        JobsOptions(timeout: Duration.zero),
        JobsOptions(keepFinishedFor: Duration.zero),
      ];

      // Act
      final codes = <JobsErrorCode>[];
      for (final options in invalid) {
        try {
          await startJobsForTest(registry: TestJobs.registry, options: options);
        } on JobsException catch (failure) {
          codes.add(failure.code);
        }
      }
      await startJobsForTest(registry: TestJobs.registry);

      // Assert
      expect(codes, List.filled(4, JobsErrorCode.invalidOptions));
      expect(Jobs.isInitialized.value, isTrue);
    },
  );

  test('two jobs of one name in a registry are refused', () async {
    // Arrange
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(Jobs.dispose);
    final doubled = JobRegistry([
      ...TestJobs.registry.types,
      ...TestJobs.registry.types,
    ]);

    // Act
    final start = startJobsForTest(registry: doubled);

    // Assert
    await expectLater(start, _throwsCode(JobsErrorCode.unknownJob));
  });

  test('a database that cannot be opened is refused as unavailable', () async {
    // Arrange
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(Jobs.dispose);
    final closed = sqlite3.openInMemory()..close();

    // Act
    final start = startJobsForTest(
      registry: TestJobs.registry,
      database: closed,
    );

    // Assert
    await expectLater(start, _throwsCode(JobsErrorCode.unavailable));
  });

  test('dispose stops the reads and closes their streams', () async {
    // Arrange
    await JobsBed.start();
    final stream = Jobs.pending.count.stream;
    final values = <int>[];
    final done = Completer<void>();
    stream.listen(values.add, onDone: done.complete);
    await pumpEventQueue();

    // Act
    await Jobs.dispose();

    // Assert
    await done.future;
    expect(values, [0]);
    expect(() => Jobs.pending.value, _throwsCode(JobsErrorCode.notInitialized));
  });

  test(
    'a job left running by a killed launch runs again after its wait',
    () async {
      // Arrange
      final database = sqlite3.openInMemory();
      final dao = await _holdTables(database);
      await JobsBed.start(database: database, paused: true);
      final id = await Jobs.enqueue(
        task: const ScriptedTask(label: 'a', retry: RetryPolicy.exponential()),
      );
      await Jobs.dispose();
      _killDuringAttempt(dao: dao, id: id);

      // Act
      final bed = await JobsBed.start(database: database);
      await Jobs.idle;
      final recovered = Jobs.byId(id).value!;
      await bed.advance(const Duration(seconds: 5));

      // Assert
      expect(recovered.state, JobState.queued);
      expect(recovered.attempts, 1);
      expect(recovered.error?.kind, JobErrorKind.interrupted);
      expect(
        recovered.nextRunAt.isAfter(
          bed.clock.now().subtract(const Duration(seconds: 5)),
        ),
        isTrue,
      );
      expect(Jobs.byId(id).value?.state, JobState.done);
      expect(Jobs.attempts(id).value.map((attempt) => attempt.result), [
        JobAttemptResult.interrupted,
        JobAttemptResult.done,
      ]);
      expect(
        Jobs.attempts(id).value.first.error?.kind,
        JobErrorKind.interrupted,
      );
    },
  );

  test('a job killed on its last attempt fails as interrupted', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    await JobsBed.start(database: database, paused: true);
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', retry: RetryPolicy.none()),
    );
    final waiting = await Jobs.enqueue(
      task: const ScriptedTask(label: 'b'),
      after: [id],
    );
    await Jobs.dispose();
    _killDuringAttempt(dao: dao, id: id);

    // Act
    await JobsBed.start(database: database);
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.failed);
    expect(Jobs.byId(id).value?.error?.kind, JobErrorKind.interrupted);
    expect(Jobs.byId(waiting).value?.state, JobState.cancelled);
    expect(Scripts.started, isEmpty);
  });

  test('dispose during a run puts the job back without counting it', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    await JobsBed.start(database: database);
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'a', script: (context) => gate.future);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();
    final context = Scripts.contexts.single;

    // Act
    await Jobs.dispose();
    gate.complete(const JobOutcome.fail('Late.'));
    await pumpEventQueue();
    Scripts.on(label: 'a', script: (context) async => const JobOutcome.done());
    await JobsBed.start(database: database);
    final restarted = Jobs.byId(id).value!;
    await Jobs.idle;

    // Assert
    expect(context.isCancelled, isTrue);
    expect(restarted.attempts, 0);
    expect(restarted.error, isNull);
    expect(Jobs.byId(id).value?.state, JobState.done);
    expect(Jobs.attempts(id).value.single.result, JobAttemptResult.done);
  });

  test('the jobs that ended long ago are deleted at the start', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    await JobsBed.start(database: database, clock: clock);
    final old = await Jobs.enqueue(task: const ScriptedTask(label: 'old'));
    await Jobs.idle;
    clock.advance(const Duration(days: 6));
    final recent = await Jobs.enqueue(
      task: const ScriptedTask(label: 'recent'),
    );
    final queued = await Jobs.enqueue(
      task: const ScriptedTask(label: 'later'),
      runAt: clock.now().add(const Duration(days: 30)),
    );
    await Jobs.idle;
    await Jobs.dispose();
    clock.advance(const Duration(days: 2));

    // Act
    await JobsBed.start(database: database, clock: clock);

    // Assert
    expect(Jobs.byId(old).value, isNull);
    expect(Jobs.attempts(old).value, isEmpty);
    expect(Jobs.byId(recent).value?.state, JobState.done);
    expect(Jobs.byId(queued).value?.state, JobState.queued);
  });
}
