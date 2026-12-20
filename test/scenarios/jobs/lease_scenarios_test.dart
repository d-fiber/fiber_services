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
import 'dart:io';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/jobs/engine/current_engine.dart';
import 'package:fiber_services/src/jobs/lease/engine_presence.dart';
import 'package:fiber_services/src/jobs/store/jobs_dao.dart';
import 'package:fiber_services/testing.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/periodic_registry.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

/// The tables of [database], held open across two starts of the queue.
Future<JobsDao> _holdTables(CommonDatabase database) async {
  final dao = await JobsDao.open(database: database, keys: MemoryKeyStore());
  addTearDown(dao.close);
  return dao;
}

/// Starts the job [id] in [dao] as the engine [owner] would, leased until
/// [until].
void _runElsewhere({required JobsDao dao, required JobId id, required String owner, DateTime? until}) {
  final row = dao.find(id) ?? (throw StateError('No job ${id.value}.'));
  dao.startAttempt(row: row, now: row.createdAt, owner: owner, leaseUntil: until ?? row.createdAt);
}

/// Inserts a job of [label] through a queue started and stopped on
/// [database], and answers its id.
Future<JobId> _enqueueAndStop({required CommonDatabase database, required String label}) async {
  await JobsBed.start(database: database, isPaused: true);
  final id = await Jobs.enqueue(task: ScriptedTask(label: label));
  await Jobs.dispose();
  return id;
}

void main() {
  test('a job an engine of this process still runs is left to it', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    final id = await _enqueueAndStop(database: database, label: 'a');
    final presence = EnginePresence()..enter('alive');
    addTearDown(() => presence.leave('alive'));
    _runElsewhere(dao: dao, id: id, owner: '$pid:alive');

    // Act
    await JobsBed.start(database: database);
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.running);
    expect(Scripts.started, isEmpty);
  });

  test('a job an engine of this process left when it stopped is taken over at once', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    final id = await _enqueueAndStop(database: database, label: 'a');
    _runElsewhere(dao: dao, id: id, owner: '$pid:gone');

    // Act
    final bed = await JobsBed.start(database: database);
    await Jobs.idle;
    await bed.advance(const Duration(minutes: 1));

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.done);
    expect(Jobs.attempts(id).value.map((attempt) => attempt.result), [
      JobAttemptResult.interrupted,
      JobAttemptResult.done,
    ]);
  });

  test('a job of another process is taken over on desktop only once its lease ran out', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    final id = await _enqueueAndStop(database: database, label: 'a');
    final start = DateTime.utc(2026);
    _runElsewhere(dao: dao, id: id, owner: 'other:engine', until: start.add(const Duration(seconds: 30)));
    final bed = await JobsBed.start(database: database, clock: JobsTestClock(start));
    await Jobs.idle;
    final before = Jobs.byId(id).value?.state;

    // Act
    await bed.advance(const Duration(seconds: 31));
    await bed.advance(const Duration(minutes: 1));

    // Assert
    expect(before, JobState.running);
    expect(Jobs.byId(id).value?.state, JobState.done);
  }, skip: Platform.isAndroid || Platform.isIOS);

  test('an end written after another engine took the job over is dropped', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    await JobsBed.start(database: database);
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'a', script: (context) => gate.future);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();
    database.execute("UPDATE jobs_jobs SET lease_owner = 'other:engine' WHERE id = ?", [id.value]);

    // Act
    gate.complete(const JobOutcome.done());
    await Jobs.idle;

    // Assert
    final row = dao.find(id);
    expect(row?.state, JobState.running);
    expect(row?.leaseOwner, 'other:engine');
    expect(dao.attemptsOf(id).single.result, JobAttemptResult.running);
  });

  test('a running attempt keeps its lease while it runs', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    final bed = await JobsBed.start(database: database);
    final gate = Completer<JobOutcome>();
    addTearDown(() => gate.isCompleted ? null : gate.complete(const JobOutcome.done()));
    Scripts.on(label: 'a', script: (context) => gate.future);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();
    final first = dao.find(id)?.leaseUntil;

    // Act
    bed.clock.advance(const Duration(seconds: 15));
    await pumpEventQueue();

    // Assert
    expect(dao.find(id)?.leaseUntil, first?.add(const Duration(seconds: 15)));
    expect(Scripts.contexts.single.isCancelled, isFalse);
  });

  test('an attempt whose lease another engine took is told to stop', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final bed = await JobsBed.start(database: database);
    Scripts.on(label: 'a', script: (context) => context.cancelled.then((_) => const JobOutcome.done()));
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();
    database.execute("UPDATE jobs_jobs SET lease_owner = 'other:engine' WHERE id = ?", [id.value]);

    // Act
    bed.clock.advance(const Duration(seconds: 15));
    await pumpEventQueue();

    // Assert
    expect(Scripts.contexts.single.isCancelled, isTrue);
    expect(Jobs.byId(id).value?.state, JobState.running);
  });

  test('an attempt the system stops goes back to the queue without counting', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    await JobsBed.start(database: database);
    Scripts.on(label: 'a', script: (context) => Completer<JobOutcome>().future);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();

    // Act
    await CurrentEngine.require().interrupt(grace: Duration.zero);

    // Assert
    final row = dao.find(id);
    expect(row?.state, JobState.queued);
    expect(row?.attempts, 0);
    expect(row?.interruptions, 1);
    expect(row?.leaseOwner, isNull);
    expect(dao.attemptsOf(id), isEmpty);
  });

  test('an attempt that answers within the grace is recorded as it answered', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    await JobsBed.start(database: database);
    Scripts.on(label: 'a', script: (context) => context.cancelled.then((_) => const JobOutcome.done()));
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();

    // Act
    await CurrentEngine.require().interrupt(grace: const Duration(seconds: 1));
    await Jobs.idle;

    // Assert
    expect(dao.find(id)?.state, JobState.done);
    expect(dao.find(id)?.interruptions, 0);
  });

  test('the fourth stop in a row by the system counts as a failed attempt', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await _holdTables(database);
    Scripts.on(label: 'a', script: (context) => Completer<JobOutcome>().future);
    final id = await _enqueueAndStop(database: database, label: 'a');
    database.execute('UPDATE jobs_jobs SET interruptions = 3 WHERE id = ?', [id.value]);
    await JobsBed.start(database: database);
    await pumpEventQueue();

    // Act
    await CurrentEngine.require().interrupt(grace: Duration.zero);

    // Assert
    final row = dao.find(id);
    expect(row?.state, JobState.queued);
    expect(row?.attempts, 1);
    expect(row?.interruptions, 0);
    expect(row?.errorKind, JobErrorKind.interrupted);
    expect(dao.attemptsOf(id).single.result, JobAttemptResult.interrupted);
  });

  test('every attempt of a job gets the same idempotency key', () async {
    // Arrange
    final bed = await JobsBed.start();
    var calls = 0;
    Scripts.on(
      label: 'a',
      script: (context) async => ++calls == 1 ? const JobOutcome.retry() : const JobOutcome.done(),
    );

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;
    await bed.advance(const Duration(hours: 1));

    // Assert
    final keys = [for (final context in Scripts.contexts) context.idempotencyKey];
    expect(keys, hasLength(2));
    expect(keys.first, keys.last);
    expect(keys.first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('each run of a periodic job gets a new idempotency key', () async {
    // Arrange
    final bed = await JobsBed.start(registry: tickingEvery(const Duration(hours: 1)));
    await Jobs.idle;

    // Act
    await bed.advance(const Duration(hours: 1));
    await bed.advance(const Duration(hours: 1));

    // Assert
    final keys = [for (final context in Scripts.contexts) context.idempotencyKey];
    expect(keys, hasLength(3));
    expect(keys.toSet().length, keys.length);
  });

  test('a job saved before keys existed keeps one key for all its attempts', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _holdTables(database);
    final id = await _enqueueAndStop(database: database, label: 'a');
    database.execute("UPDATE jobs_jobs SET idempotency_key = '' WHERE id = ?", [id.value]);
    var calls = 0;
    Scripts.on(
      label: 'a',
      script: (context) async => ++calls == 1 ? const JobOutcome.retry() : const JobOutcome.done(),
    );
    final bed = await JobsBed.start(database: database);
    await Jobs.idle;

    // Act
    await bed.advance(const Duration(hours: 1));

    // Assert
    final keys = [for (final context in Scripts.contexts) context.idempotencyKey];
    expect(keys, hasLength(2));
    expect(keys.first, keys.last);
    expect(keys.first, startsWith('job-${id.value}-'));
  });

  test('the remaining time is unknown while the app runs as usual', () async {
    // Arrange
    await JobsBed.start();

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    expect(Scripts.contexts.single.remaining, isNull);
  });

  test('a job another connection made due runs once the queue looks for foreign writes', () async {
    // Arrange
    final folder = Directory.systemTemp.createTempSync('jobs_foreign');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/app.sqlite';
    await JobsBed.start(database: sqlite3.open(path));
    final later = DateTime.utc(2026, 1, 2);
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a'),
      runAt: later,
    );
    await Jobs.idle;
    final other = sqlite3.open(path);
    addTearDown(other.close);
    other.execute('UPDATE jobs_jobs SET next_run_at = created_at WHERE id = ?', [id.value]);

    // Act
    CurrentEngine.require().checkForeignWrites();
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('a followed read sees the writes of another connection within two seconds', () async {
    // Arrange
    final folder = Directory.systemTemp.createTempSync('jobs_foreign');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/app.sqlite';
    final bed = await JobsBed.start(database: sqlite3.open(path), isPaused: true);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    final seen = <int>[];
    final subscription = Jobs.pending.count.stream.listen(seen.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    final other = sqlite3.open(path);
    addTearDown(other.close);
    other.execute("UPDATE jobs_jobs SET state = 'cancelled', active_key = NULL WHERE id = ?", [id.value]);

    // Act
    bed.clock.advance(const Duration(seconds: 2));
    await pumpEventQueue();

    // Assert
    expect(seen.last, 0);
  });
}
