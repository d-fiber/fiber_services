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
import 'package:fiber_services/gen/database/jobs.tables.g.dart';
import 'package:fiber_services/src/jobs/storage/jobs_dao.dart';
import 'package:fiber_services/testing.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/periodic_registry.dart';
import '../../support/jobs/tasks/scripts.dart';

const Duration _hour = Duration(hours: 1);

Matcher _throwsCode(JobsErrorCode code) =>
    throwsA(isA<JobsException>().having((failure) => failure.code, 'code', code));

/// The tables of [database], held open across two starts of the queue, as
/// the file of the app is across two launches.
Future<JobsDao> _holdTables(CommonDatabase database) async {
  final dao = JobsDao();
  await dao.initialize(database: database, keys: MemoryKeyStore());
  addTearDown(dao.dispose);
  return dao;
}

/// The periodic job of the kind tick, `null` when none holds its key.
JobInfo? get _tick => Jobs.byKey(tickKey).value;

void main() {
  test('a periodic kind runs at the start, then again after each '
      'interval', () async {
    // Arrange
    final bed = await JobsBed.start(registry: tickingEvery(_hour));
    await Jobs.idle;
    final first = _tick;

    // Act
    await bed.advance(const Duration(minutes: 59));
    final early = Scripts.started.length;
    await bed.advance(const Duration(minutes: 1));
    await bed.advance(_hour);

    // Assert
    expect(first?.state, JobState.queued);
    expect(first?.attempts, 0);
    expect(first?.interval, _hour);
    expect(first?.key, tickKey);
    expect(first?.nextRunAt, bed.clock.now().subtract(_hour));
    expect(early, 1);
    expect(Scripts.started, ['tick', 'tick', 'tick']);
    expect(Jobs.attempts(_tick!.id).value.map((attempt) => attempt.number), [1, 1, 1]);
  });

  test('a periodic job that fails for good runs again at its next '
      'interval', () async {
    // Arrange
    Scripts.on(label: 'tick', script: (_) async => const JobOutcome.fail('Down.'));
    final bed = await JobsBed.start(registry: tickingEvery(_hour));
    await Jobs.idle;
    final failed = _tick;
    Scripts.on(label: 'tick', script: (_) async => const JobOutcome.done());

    // Act
    await bed.advance(_hour);

    // Assert
    expect(failed?.state, JobState.queued);
    expect(failed?.error?.kind, JobErrorKind.failed);
    expect(_tick?.error, isNull);
    expect(Jobs.failed.count.value, 0);
  });

  test('a new start keeps the periodic job and its next run, and takes '
      'the new interval', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;
    final before = _tick;
    await Jobs.dispose();

    // Act
    final bed = await JobsBed.start(registry: tickingEvery(const Duration(hours: 2)), database: database, clock: clock);
    await Jobs.idle;

    // Assert
    expect(_tick?.id, before?.id);
    expect(_tick?.interval, const Duration(hours: 2));
    expect(_tick?.nextRunAt, before?.nextRunAt);
    expect(Scripts.started, ['tick']);
    expect(bed.clock.pendingTimers, 1);
  });

  test('a new start gives the periodic job the priority, requirements and '
      'retry policy its task declares now', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;
    final before = _tick;
    await Jobs.dispose();

    // Act
    await JobsBed.start(registry: urgentTickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;

    // Assert
    expect(before?.priority, JobPriority.normal);
    expect(_tick?.id, before?.id);
    expect(_tick?.priority, JobPriority.high);
    expect(_tick?.requirements, [JobRequirement.network]);
    expect(_tick?.maxAttempts, 1);
    expect(_tick?.nextRunAt, before?.nextRunAt);
  });

  test('removing the override of every cancels the periodic job at the next start', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;
    final id = _tick?.id;
    await Jobs.dispose();

    // Act
    final bed = await JobsBed.start(registry: tickingOnce, database: database, clock: clock);
    await bed.advance(const Duration(hours: 3));

    // Assert
    expect(id, isNotNull);
    expect(Jobs.byId(id!).value?.state, JobState.cancelled);
    expect(Jobs.pending.count.value, 0);
    expect(Scripts.started, ['tick']);
    expect(bed.clock.pendingTimers, 0);
  });

  test('a periodic job whose kind no longer exists waits at the next start, '
      'and runs again once its kind is back', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;
    final id = _tick?.id;
    await Jobs.dispose();

    // Act
    final bed = await JobsBed.start(registry: withoutTick, database: database, clock: clock);
    final before = Jobs.byId(id!).value?.attempts;
    await bed.advance(_hour * 2);
    final waiting = Jobs.byId(id).value;
    await Jobs.dispose();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);

    // Assert
    expect(waiting?.state, JobState.queued);
    expect(waiting?.attempts, before);
    expect(Jobs.byId(id).value?.state, isIn([JobState.queued, JobState.running]));
    expect(Jobs.pending.count.value + Jobs.running.count.value, 1);
  });

  test('a periodic job saved under another key than its name is cancelled, '
      'and the kind runs under its name', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    final clock = JobsTestClock();
    final now = clock.now();
    final legacy = dao.writes.insert(
      draft: JobRowDraft(
        name: tickName,
        params: '{}',
        state: JobState.queued,
        priority: JobPriority.normal,
        attempts: 0,
        maxAttempts: 10,
        retryFirst: const Duration(seconds: 5),
        retryMax: _hour,
        nextRunAt: now.add(_hour),
        interval: _hour,
        requirements: const [],
        key: const JobKey('sync'),
        activeKey: const JobKey('sync'),
        createdAt: now,
        updatedAt: now,
      ),
      after: const [],
    );

    // Act
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(legacy).value?.state, JobState.cancelled);
    expect(_tick?.id, isNot(legacy));
    expect(Scripts.started, ['tick']);
  });

  test('a cancelled periodic job runs no more until the next start, which '
      'schedules it again', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    final bed = await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;
    final id = _tick!.id;

    // Act
    await Jobs.cancel(id);
    await bed.advance(const Duration(hours: 3));
    final pendingTimers = bed.clock.pendingTimers;
    await Jobs.dispose();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.cancelled);
    expect(pendingTimers, 0);
    expect(_tick?.id, isNot(id));
    expect(Scripts.started, ['tick', 'tick']);
  });

  test('an every that answers null cancels the periodic job at the next start', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final clock = JobsTestClock();
    await JobsBed.start(registry: tickingEvery(_hour), database: database, clock: clock);
    await Jobs.idle;
    final id = _tick?.id;
    await Jobs.dispose();

    // Act
    await JobsBed.start(registry: tickingEvery(null), database: database, clock: clock);

    // Assert
    expect(Jobs.byId(id!).value?.state, JobState.cancelled);
    expect(Jobs.pending.count.value, 0);
  });

  test('a periodic task enqueued by hand runs once, next to the periodic '
      'job', () async {
    // Arrange
    final bed = await JobsBed.start(registry: tickingEvery(_hour));
    await Jobs.idle;

    // Act
    final once = await Jobs.enqueue(task: const EveryTickTask(_hour));
    await bed.advance(Duration.zero);

    // Assert
    expect(once, isNot(_tick?.id));
    expect(Jobs.byId(once).value?.state, JobState.done);
    expect(Jobs.byId(once).value?.interval, isNull);
    expect(_tick?.state, JobState.queued);
    expect(Scripts.started, ['tick', 'tick']);
  });

  test('an interval of zero fails the start', () async {
    // Act
    final start = JobsBed.start(registry: tickingEvery(Duration.zero));

    // Assert
    await expectLater(start, _throwsCode(JobsErrorCode.invalidOptions));
  });

  test('a negative interval fails the start', () async {
    // Act
    final start = JobsBed.start(registry: tickingEvery(-_hour));

    // Assert
    await expectLater(start, _throwsCode(JobsErrorCode.invalidOptions));
  });

  test('a periodic task that requires what this system does not report '
      'fails the start', () async {
    // Act
    final start = JobsBed.start(
      registry: urgentTickingEvery(_hour),
      requirements: FakeJobRequirements(unsupported: [JobRequirement.network]),
    );

    // Assert
    await expectLater(start, _throwsCode(JobsErrorCode.unsupportedRequirement));
  });
}
