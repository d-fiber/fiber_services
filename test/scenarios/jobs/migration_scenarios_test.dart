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
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/jobs_dao_support.dart';
import '../../support/jobs/tasks/migrated_task.dart';
import '../../support/jobs/tasks/probe_tasks.dart';
import '../../support/jobs/tasks/scripts.dart';
import '../../support/jobs/tasks/test_jobs.dart';

/// Writes in [database] the job 41, named [name] with [params], as an
/// earlier version of the app left it in the queue.
Future<void> _saveOldJob({required CommonDatabase database, required String name, required String params}) async {
  await initializedJobsDao(database);
  final at = enqueuedAt.microsecondsSinceEpoch;
  database.execute(
    'INSERT INTO jobs_jobs (id, name, params, state, priority, attempts, '
    'max_attempts, retry_first, retry_max, next_run_at, requirements, '
    'created_at, updated_at) '
    "VALUES (41, ?, ?, 'queued', 1, 0, 3, 5000000, 3600000000, ?, 0, ?, ?)",
    [name, params, at, at, at],
  );
}

/// The registry of the tests without [SendNote], as a version of the app
/// that knows neither `send_note` nor `post_note`.
final JobRegistry _withoutSendNote = JobRegistry([
  for (final type in testJobRegistry.types)
    if (type != sendNoteJobType) type,
]);

void main() {
  test('a job saved before a parameter with a default was added runs with that default', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _saveOldJob(database: database, name: 'send_note', params: '{"text":"hello"}');

    // Act
    await JobsBed.start(database: database, clock: JobsTestClock(enqueuedAt));
    await Jobs.idle;

    // Assert
    final note = Scripts.received.single as SendNote;
    expect(note.text, 'hello');
    expect(note.copies, 2);
    expect(note.tag, isNull);
    expect(Jobs.byId(const JobId(41)).value?.state, JobState.done);
  });

  test('a job saved with a field its task no longer has runs without it', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _saveOldJob(database: database, name: 'send_note', params: '{"text":"hello","copies":5,"urgent":true}');

    // Act
    await JobsBed.start(database: database, clock: JobsTestClock(enqueuedAt));
    await Jobs.idle;

    // Assert
    final note = Scripts.received.single as SendNote;
    expect(note.text, 'hello');
    expect(note.copies, 5);
    expect(Jobs.byId(const JobId(41)).value?.state, JobState.done);
  });

  test('a job of an unknown name waits without running while the others run, '
      'then runs once its name comes back through previousNames', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    await _saveOldJob(database: database, name: 'post_note', params: '{"text":"hello"}');
    final clock = JobsTestClock(enqueuedAt);
    await JobsBed.start(registry: _withoutSendNote, database: database, clock: clock);
    final other = await Jobs.enqueue(task: const WaitTask(step: Duration.zero, steps: 1));
    await Jobs.idle;
    final waiting = Jobs.byId(const JobId(41)).value;
    final otherState = Jobs.byId(other).value?.state;
    await Jobs.dispose();

    // Act
    await startJobsForTest(registry: testJobRegistry, database: database, clock: clock);
    await Jobs.idle;

    // Assert
    expect(waiting?.state, JobState.queued);
    expect(waiting?.attempts, 0);
    expect(waiting?.error, isNull);
    expect(otherState, JobState.done);
    expect((Scripts.received.single as SendNote).text, 'hello');
    expect(Jobs.byId(const JobId(41)).value?.state, JobState.done);
  });

  test('the queue refuses a registry where a previous name is the name of another job', () async {
    // Arrange
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(Jobs.dispose);
    const clash = JobType<SendNote>(
      name: JobName('copy_note'),
      encode: _unused,
      decode: _unusedDecode,
      previousNames: [JobName('send_note')],
    );

    // Act
    final start = startJobsForTest(registry: JobRegistry([...testJobRegistry.types, clash]));

    // Assert
    await expectLater(
      start,
      throwsA(isA<JobsException>().having((failure) => failure.code, 'code', JobsErrorCode.unknownJob)),
    );
  });
}

JobParams _unused(SendNote task) => const JobParams({});

SendNote _unusedDecode(JobParams params) => const SendNote(text: '');
