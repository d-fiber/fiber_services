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

import 'dart:io';

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error_kind.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../support/jobs/jobs_dao_support.dart';

const JobError _thrown = JobError(kind: JobErrorKind.thrown, type: 'SocketException', message: 'Connection reset');

const JobError _dependencyFailed = JobError(
  kind: JobErrorKind.dependencyFailed,
  message: 'A job it waited for failed.',
);

final DateTime _later = enqueuedAt.add(const Duration(minutes: 1));

void main() {
  group('insert and the reads by id and key', () {
    test('insert answers the id find reads the job back with', () async {
      // Arrange
      final dao = await initializedJobsDao();

      // Act
      final id = dao.writes.insert(
        draft: jobDraft(priority: JobPriority.high, requirements: [JobRequirement.charging, JobRequirement.network]),
        after: const [],
      );

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.name, const JobName('upload'));
      expect(row.state, JobState.queued);
      expect(row.priority, JobPriority.high);
      expect(row.requirements, [JobRequirement.network, JobRequirement.charging]);
      expect(dao.reads.key(JobId(id.value + 1)).get(), isNull);
    });

    test('a key held by a queued job refuses a second job', () async {
      // Arrange
      final dao = await initializedJobsDao();
      dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );

      // Act
      void insertAgain() => dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );

      // Assert
      expect(insertAgain, throwsA(isA<DatabaseWriteRejectedError>()));
      expect(dao.reads.state(JobState.queued).count(), 1);
    });

    test('activeWithKey finds the job holding a key, latestWithKey the last '
        'job given it', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final first = dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );
      dao.writes.finish(id: first, state: JobState.done, now: _later);
      final second = dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );

      // Act
      final active = dao.reads.active(const JobKey('sync')).get();
      final latest = dao.reads.latest(const JobKey('sync')).get();

      // Assert
      expect(active?.id, second);
      expect(latest?.id, second);
      expect(dao.reads.active(const JobKey('other')).get(), isNull);
      expect(dao.reads.latest(const JobKey('other')).get(), isNull);
    });

    test('an ended job frees its key but keeps it for latestWithKey', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );

      // Act
      dao.writes.finish(id: id, state: JobState.done, now: _later);

      // Assert
      expect(dao.reads.active(const JobKey('sync')).get(), isNull);
      expect(dao.reads.latest(const JobKey('sync')).get()?.id, id);
    });
  });

  group('the pick', () {
    test('ready gives the most urgent first, then the one due first, then '
        'the one inserted first', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final lowEarly = dao.writes.insert(
        draft: jobDraft(priority: JobPriority.low),
        after: const [],
      );
      final normalLate = dao.writes.insert(
        draft: jobDraft(nextRunAt: enqueuedAt.add(const Duration(seconds: 1))),
        after: const [],
      );
      final normalFirst = dao.writes.insert(draft: jobDraft(), after: const []);
      final normalSecond = dao.writes.insert(draft: jobDraft(), after: const []);
      final high = dao.writes.insert(
        draft: jobDraft(priority: JobPriority.high),
        after: const [],
      );

      // Act
      final ready = dao.reads.ready(now: _later, unmetMask: 0, limit: 10);

      // Assert
      expect(ready, [high, normalFirst, normalSecond, normalLate, lowEarly]);
      expect(dao.reads.state(JobState.queued).get().map((row) => row.id), ready);
    });

    test('ready stops at its limit', () async {
      // Arrange
      final dao = await initializedJobsDao();
      for (var index = 0; index < 5; index++) {
        dao.writes.insert(draft: jobDraft(), after: const []);
      }

      // Act
      final ready = dao.reads.ready(now: _later, unmetMask: 0, limit: 2);

      // Assert
      expect(ready, hasLength(2));
    });

    test('ready leaves out the jobs not due, those whose requirement is '
        'unmet, and those waiting for a job not done', () async {
      // Arrange
      final dao = await initializedJobsDao();
      dao.writes.insert(
        draft: jobDraft(nextRunAt: _later.add(const Duration(hours: 1))),
        after: const [],
      );
      dao.writes.insert(
        draft: jobDraft(requirements: [JobRequirement.charging]),
        after: const [],
      );
      final first = dao.writes.insert(draft: jobDraft(), after: const []);
      final waiting = dao.writes.insert(draft: jobDraft(), after: [first]);

      // Act
      final before = dao.reads.ready(now: _later, unmetMask: JobRequirement.charging.bit, limit: 10);
      dao.writes.finish(id: first, state: JobState.done, now: _later);
      final after = dao.reads.ready(now: _later, unmetMask: JobRequirement.charging.bit, limit: 10);

      // Assert
      expect(before, [first]);
      expect(after, [waiting]);
    });

    test('nextDue gives the first time a queued job is due after now', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final soon = _later.add(const Duration(minutes: 5));
      dao.writes
        ..insert(draft: jobDraft(), after: const [])
        ..insert(
          draft: jobDraft(nextRunAt: _later.add(const Duration(hours: 1))),
          after: const [],
        )
        ..insert(
          draft: jobDraft(nextRunAt: soon),
          after: const [],
        );

      // Act
      final due = dao.reads.nextDue(_later);

      // Assert
      expect(due, soon);
      expect(dao.reads.nextDue(soon), _later.add(const Duration(hours: 1)));
      expect(dao.reads.nextDue(_later.add(const Duration(days: 1))), isNull);
    });

    test('anyQueuedRequiring tells whether a queued job needs a '
        'requirement', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(
        draft: jobDraft(requirements: [JobRequirement.network]),
        after: const [],
      );

      // Act
      final isQueuedBefore = dao.reads.anyQueuedRequiring(JobRequirement.network);
      dao.writes.finish(id: id, state: JobState.done, now: _later);
      final isQueuedAfter = dao.reads.anyQueuedRequiring(JobRequirement.network);

      // Assert
      expect(isQueuedBefore, isTrue);
      expect(dao.reads.anyQueuedRequiring(JobRequirement.charging), isFalse);
      expect(isQueuedAfter, isFalse);
    });
  });

  group('the dependencies', () {
    test('reaches follows a chain of jobs one way only', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final first = dao.writes.insert(draft: jobDraft(), after: const []);
      final second = dao.writes.insert(draft: jobDraft(), after: [first]);
      final third = dao.writes.insert(draft: jobDraft(), after: [second]);

      // Act
      final isReachedDown = dao.reads.reaches(target: first, from: third);
      final isReachedUp = dao.reads.reaches(target: third, from: first);

      // Assert
      expect(isReachedDown, isTrue);
      expect(isReachedUp, isFalse);
      expect(dao.reads.reaches(target: first, from: first), isTrue);
    });

    test('addDependencies keeps a dependency listed twice once', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final first = dao.writes.insert(draft: jobDraft(), after: const []);
      final waiting = dao.writes.insert(draft: jobDraft(), after: [first]);

      // Act
      dao.writes.addDependencies(job: waiting, after: [first, first]);
      dao.writes.finish(id: first, state: JobState.done, now: _later);

      // Assert
      expect(dao.reads.ready(now: _later, unmetMask: 0, limit: 10), [waiting]);
    });

    test('stoppedDependencies gives the jobs waited for that failed or were '
        'cancelled', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final failed = dao.writes.insert(draft: jobDraft(), after: const []);
      final cancelled = dao.writes.insert(draft: jobDraft(), after: const []);
      final done = dao.writes.insert(draft: jobDraft(), after: const []);
      final waiting = dao.writes.insert(draft: jobDraft(), after: [failed, cancelled, done]);

      // Act
      dao.writes
        ..finish(id: failed, state: JobState.failed, now: _later)
        ..finish(id: cancelled, state: JobState.cancelled, now: _later)
        ..finish(id: done, state: JobState.done, now: _later);

      // Assert
      expect(dao.reads.stoppedDependencies(waiting)..sort(_byValue), [failed, cancelled]);
    });

    test('cancelWaiting cancels the queued jobs of the whole chain and '
        'leaves a running one', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final root = dao.writes.insert(draft: jobDraft(), after: const []);
      final child = dao.writes.insert(
        draft: jobDraft(key: const JobKey('child')),
        after: [root],
      );
      final grandchild = dao.writes.insert(draft: jobDraft(), after: [child]);
      final running = dao.writes.insert(draft: jobDraft(), after: [root]);
      dao.attempts.start(
        row: requireJob(dao: dao, id: running),
        now: _later,
      );

      // Act
      final cancelled = dao.writes.cancelWaiting(id: root, now: _later, error: _dependencyFailed);

      // Assert
      expect(cancelled..sort(_byValue), [child, grandchild]);
      final childRow = requireJob(dao: dao, id: child);
      expect(childRow.state, JobState.cancelled);
      expect(childRow.activeKey, isNull);
      expect(childRow.errorKind, JobErrorKind.dependencyFailed);
      expect(childRow.finishedAt, _later);
      expect(requireJob(dao: dao, id: running).state, JobState.running);
    });

    test('cancelWaiting answers nothing when no job waits', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);

      // Act
      final cancelled = dao.writes.cancelWaiting(id: id, now: _later, error: _dependencyFailed);

      // Assert
      expect(cancelled, isEmpty);
    });
  });

  group('the attempts', () {
    test('startAttempt marks the job running and records the attempt', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);

      // Act
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.state, JobState.running);
      expect(row.attempts, 1);
      expect(row.updatedAt, _later);
      expect(dao.reads.running.get().map((job) => job.id), [id]);
      final attempts = dao.reads.attempts(id).get();
      expect(attempts.map((attempt) => attempt.number), [1]);
      expect(attempts.single.result, JobAttemptResult.running);
      expect(attempts.single.startedAt, _later);
    });

    test('endAttempt keeps how the attempt ended and the error it '
        'threw', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      final attempt = dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      )!;

      // Act
      dao.attempts.end(id: attempt, result: JobAttemptResult.thrown, now: _later, error: _thrown);

      // Assert
      final row = dao.reads.attempts(id).get().single;
      expect(row.result, JobAttemptResult.thrown);
      expect(row.endedAt, _later);
      expect(row.errorType, 'SocketException');
      expect(row.errorMessage, 'Connection reset');
    });

    test('attemptsOf gives the attempts of one job, the first first', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      final other = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: other),
        now: _later,
      );

      // Act
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );
      dao.writes.requeue(id: id, at: _later, now: _later);
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );

      // Assert
      expect(dao.reads.attempts(id).get().map((attempt) => attempt.number), [1, 2]);
    });

    test('interruptAttempts ends the attempts still running as '
        'interrupted', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: enqueuedAt,
      );

      // Act
      dao.attempts.interrupt(id: id, now: _later);

      // Assert
      final attempt = dao.reads.attempts(id).get().single;
      expect(attempt.result, JobAttemptResult.interrupted);
      expect(attempt.endedAt, _later);
    });

    test('putBack queues the job as if the attempt never started', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      final attempt = dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      )!;

      // Act
      dao.attempts.putBack(id: id, attempt: attempt, attempts: 0, now: _later);

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.state, JobState.queued);
      expect(row.attempts, 0);
      expect(dao.reads.attempts(id).get(), isEmpty);
    });

    test('startAttempt leases the job, and a second start of it writes nothing', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      final row = requireJob(dao: dao, id: id);
      final until = _later.add(const Duration(minutes: 1));
      dao.attempts.start(row: row, now: _later, owner: '1:a', leaseUntil: until);

      // Act
      final second = dao.attempts.start(row: row, now: _later, owner: '1:b', leaseUntil: until);

      // Assert
      final started = requireJob(dao: dao, id: id);
      expect(second, isNull);
      expect(started.leaseOwner, '1:a');
      expect(started.leaseUntil, until);
      expect(started.attempts, 1);
      expect(dao.reads.attempts(id).get(), hasLength(1));
    });

    test('renewLease pushes back the lease of its owner only', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
        owner: '1:a',
        leaseUntil: _later,
      );
      final until = _later.add(const Duration(minutes: 5));

      // Act
      final isOwner = dao.leases.renew(id: id, owner: '1:a', until: until);
      final isOther = dao.leases.renew(id: id, owner: '1:b', until: _later);

      // Assert
      expect(isOwner, isTrue);
      expect(isOther, isFalse);
      expect(requireJob(dao: dao, id: id).leaseUntil, until);
      expect(dao.leases.isLeasedTo(id: id, owner: '1:a'), isTrue);
      expect(dao.leases.isLeasedTo(id: id, owner: '1:b'), isFalse);
    });

    test('putBack drops the lease and keeps the count of interruptions given', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      final attempt = dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
        owner: '1:a',
        leaseUntil: _later,
      )!;

      // Act
      dao.attempts.putBack(id: id, attempt: attempt, attempts: 0, now: _later, interruptions: 2);

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.leaseOwner, isNull);
      expect(row.leaseUntil, isNull);
      expect(row.interruptions, 2);
    });

    test('setProgress of another owner than the one leased writes nothing', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
        owner: '1:a',
        leaseUntil: _later,
      );

      // Act
      dao.writes
        ..setProgress(id: id, progress: 0.5, owner: '1:b')
        ..setProgress(id: id, progress: 0.25, owner: '1:a');

      // Assert
      expect(requireJob(dao: dao, id: id).progress, 0.25);
    });
  });

  group('the moves of a job', () {
    test('requeue and finish drop the lease and the interruptions, and requeue sets a new key', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final first = dao.writes.insert(draft: jobDraft(), after: const []);
      final second = dao.writes.insert(draft: jobDraft(), after: const []);
      for (final id in [first, second]) {
        final attempt = dao.attempts.start(
          row: requireJob(dao: dao, id: id),
          now: _later,
          owner: '1:a',
          leaseUntil: _later,
        )!;
        dao.attempts
          ..putBack(id: id, attempt: attempt, attempts: 0, now: _later, interruptions: 1)
          ..start(
            row: requireJob(dao: dao, id: id),
            now: _later,
            owner: '1:a',
            leaseUntil: _later,
          );
      }

      // Act
      dao.writes
        ..requeue(id: first, at: _later, now: _later, attempts: 0, idempotencyKey: 'next')
        ..finish(id: second, state: JobState.done, now: _later);

      // Assert
      for (final id in [first, second]) {
        final row = requireJob(dao: dao, id: id);
        expect(row.leaseOwner, isNull);
        expect(row.leaseUntil, isNull);
        expect(row.interruptions, 0);
      }
      expect(requireJob(dao: dao, id: first).idempotencyKey, 'next');
    });

    test('dataVersion moves only with the writes of another connection', () async {
      // Arrange
      final folder = Directory.systemTemp.createTempSync('jobs_version');
      addTearDown(() => folder.deleteSync(recursive: true));
      final path = '${folder.path}/jobs.sqlite';
      final dao = await initializedJobsDao(sqlite3.open(path));
      final other = sqlite3.open(path);
      addTearDown(other.close);
      final start = dao.dataVersion();
      dao.writes.insert(draft: jobDraft(), after: const []);
      final afterOwn = dao.dataVersion();

      // Act
      other.execute("UPDATE jobs_jobs SET name = 'renamed'");

      // Assert
      expect(afterOwn, start);
      expect(dao.dataVersion(), isNot(start));
    });

    test('requeue queues the job again, due later, with its error', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );
      final at = _later.add(const Duration(seconds: 10));

      // Act
      dao.writes.requeue(id: id, at: at, now: _later, error: _thrown, attempts: 0);

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.state, JobState.queued);
      expect(row.nextRunAt, at);
      expect(row.attempts, 0);
      expect(row.errorKind, JobErrorKind.thrown);
      expect(row.errorType, 'SocketException');
      expect(row.errorMessage, 'Connection reset');
    });

    test('requeue without attempts keeps the count of attempts', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );

      // Act
      dao.writes.requeue(id: id, at: _later, now: _later);

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.attempts, 1);
      expect(row.errorKind, isNull);
    });

    test('finish ends the job with its error and frees its key', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );

      // Act
      dao.writes.finish(id: id, state: JobState.failed, now: _later, error: _thrown);

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.state, JobState.failed);
      expect(row.finishedAt, _later);
      expect(row.activeKey, isNull);
      expect(row.key, const JobKey('sync'));
      expect(row.errorKind, JobErrorKind.thrown);
    });

    test('retry queues an ended job again as new, its key held again', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(
        draft: jobDraft(key: const JobKey('sync')),
        after: const [],
      );
      dao.attempts.start(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );
      dao.writes.finish(id: id, state: JobState.failed, now: _later, error: _thrown);

      // Act
      dao.writes.retry(
        row: requireJob(dao: dao, id: id),
        now: _later,
      );

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.state, JobState.queued);
      expect(row.attempts, 0);
      expect(row.nextRunAt, _later);
      expect(row.activeKey, const JobKey('sync'));
      expect(row.errorKind, isNull);
      expect(row.finishedAt, isNull);
    });

    test('setProgress keeps how far the attempt went', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(draft: jobDraft(), after: const []);

      // Act
      dao.writes.setProgress(id: id, progress: 0.25);

      // Assert
      expect(requireJob(dao: dao, id: id).progress, 0.25);
    });

    test('setPeriodic gives a periodic job its options of now', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final id = dao.writes.insert(
        draft: jobDraft(key: const JobKey('tick'), interval: const Duration(hours: 1)),
        after: const [],
      );

      // Act
      dao.writes.setPeriodic(
        id: id,
        interval: const Duration(hours: 2),
        priority: JobPriority.low,
        requirements: [JobRequirement.unmeteredNetwork],
        maxAttempts: 7,
        retryFirst: const Duration(seconds: 1),
        retryMax: const Duration(minutes: 1),
        now: _later,
      );

      // Assert
      final row = requireJob(dao: dao, id: id);
      expect(row.interval, const Duration(hours: 2));
      expect(row.priority, JobPriority.low);
      expect(row.requirements, [JobRequirement.unmeteredNetwork]);
      expect(row.maxAttempts, 7);
      expect(row.retryFirst, const Duration(seconds: 1));
      expect(row.retryMax, const Duration(minutes: 1));
      expect(row.nextRunAt, enqueuedAt);
    });

    test('activePeriodic gives the periodic jobs that still hold their '
        'key', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final periodic = dao.writes.insert(
        draft: jobDraft(key: const JobKey('tick'), interval: const Duration(hours: 1)),
        after: const [],
      );
      final ended = dao.writes.insert(
        draft: jobDraft(key: const JobKey('old'), interval: const Duration(hours: 1)),
        after: const [],
      );
      dao.writes
        ..insert(
          draft: jobDraft(key: const JobKey('once')),
          after: const [],
        )
        ..finish(id: ended, state: JobState.cancelled, now: _later);

      // Act
      final active = dao.reads.periodic.get();

      // Assert
      expect(active.map((row) => row.id), [periodic]);
    });
  });

  group('the reads by state', () {
    test('inState gives the ended jobs the latest ended first, and '
        'countInState counts them', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final first = dao.writes.insert(draft: jobDraft(), after: const []);
      final second = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.writes
        ..insert(draft: jobDraft(), after: const [])
        ..finish(id: second, state: JobState.done, now: enqueuedAt)
        ..finish(id: first, state: JobState.done, now: _later);

      // Act
      final done = dao.reads.state(JobState.done).get();

      // Assert
      expect(done.map((row) => row.id), [first, second]);
      expect(dao.reads.state(JobState.done).count(), 2);
      expect(dao.reads.state(JobState.queued).count(), 1);
      expect(dao.reads.state(JobState.running).count(), 0);
    });

    test('inState gives the running jobs in the order they were '
        'inserted', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final first = dao.writes.insert(draft: jobDraft(), after: const []);
      final second = dao.writes.insert(draft: jobDraft(), after: const []);

      // Act
      dao.attempts
        ..start(
          row: requireJob(dao: dao, id: second),
          now: _later,
        )
        ..start(
          row: requireJob(dao: dao, id: first),
          now: _later,
        );

      // Assert
      expect(dao.reads.state(JobState.running).get().map((row) => row.id), [first, second]);
    });
  });

  group('the retention', () {
    test('purge deletes the jobs ended before the cutoff with their attempts, '
        'and keeps the others', () async {
      // Arrange
      final dao = await initializedJobsDao();
      final old = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.attempts.start(
        row: requireJob(dao: dao, id: old),
        now: enqueuedAt,
      );
      dao.writes.finish(id: old, state: JobState.done, now: enqueuedAt);
      final recent = dao.writes.insert(draft: jobDraft(), after: const []);
      dao.writes.finish(id: recent, state: JobState.failed, now: _later);
      final queued = dao.writes.insert(draft: jobDraft(), after: const []);
      final waiting = dao.writes.insert(draft: jobDraft(), after: [old]);

      // Act
      final deleted = dao.writes.purge(enqueuedAt.add(const Duration(seconds: 1)));

      // Assert
      expect(deleted, 1);
      expect(dao.reads.key(old).get(), isNull);
      expect(dao.reads.attempts(old).get(), isEmpty);
      expect(dao.reads.key(recent).get(), isNotNull);
      expect(dao.reads.key(queued).get(), isNotNull);
      expect(dao.reads.ready(now: _later, unmetMask: 0, limit: 10), [queued, waiting]);
    });

    test('purge deletes nothing when no job ended before the cutoff', () async {
      // Arrange
      final dao = await initializedJobsDao();
      dao.writes.insert(draft: jobDraft(), after: const []);

      // Act
      final deleted = dao.writes.purge(_later);

      // Assert
      expect(deleted, 0);
      expect(dao.reads.state(JobState.queued).count(), 1);
    });
  });

  group('the transactions and the lease', () {
    test('a transaction that throws keeps none of its writes', () async {
      // Arrange
      final dao = await initializedJobsDao();

      // Act
      void failing() => dao.transaction<void>(() {
        dao.writes.insert(draft: jobDraft(), after: const []);
        throw StateError('stop');
      });

      // Assert
      expect(failing, throwsStateError);
      expect(dao.reads.state(JobState.queued).count(), 0);
    });

    test('a transaction answers what its action answers', () async {
      // Arrange
      final dao = await initializedJobsDao();

      // Act
      final id = dao.transaction(() => dao.writes.insert(draft: jobDraft(), after: const []));

      // Assert
      expect(dao.reads.key(id).get(), isNotNull);
    });

    test('a call after close throws, and a second close does nothing', () async {
      // Arrange
      final dao = await initializedJobsDao();

      // Act
      await dao.dispose();
      await dao.dispose();

      // Assert
      expect(() => dao.reads.state(JobState.queued).count(), throwsA(isA<NotInitializedError>()));
    });
  });
}

int _byValue(JobId a, JobId b) => a.value.compareTo(b.value);
