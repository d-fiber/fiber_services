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
import 'dart:isolate';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';
import '../../support/jobs/tasks/test_jobs.dart';

const int _jobs = 1000;

/// Runs each attempt for a millisecond, so that both queues work at once.
void _slowJobs() => Scripts.on(
  label: 'job',
  script: (context) => Future<JobOutcome>.delayed(const Duration(milliseconds: 1), () => const JobOutcome.done()),
);

/// Starts a second queue on the file at [path] in this isolate, waits
/// until no job is queued anymore, stops it, and answers how many attempts
/// it ran.
Future<int> _drainElsewhere(String path) async {
  _slowJobs();
  await startJobsForTest(registry: TestJobs.registry, database: sqlite3.open(path));
  final database = sqlite3.open(path);
  while (database.select("SELECT 1 FROM jobs_jobs WHERE state != 'done' LIMIT 1").isNotEmpty) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  database.close();
  await Jobs.dispose();
  return Scripts.started.length;
}

void main() {
  test('two queues on one file run each job once, never at the same time', () async {
    // Arrange
    final folder = Directory.systemTemp.createTempSync('jobs_two_engines');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/app.sqlite';
    sqlite3.open(path)
      ..execute('PRAGMA journal_mode = WAL')
      ..close();
    await JobsBed.start(database: sqlite3.open(path), clock: JobsTestClock(DateTime.now()), isPaused: true);
    for (var index = 0; index < _jobs; index++) {
      await Jobs.enqueue(task: const ScriptedTask(label: 'job'));
    }
    _slowJobs();

    // Act
    final elsewhere = Isolate.run(() => _drainElsewhere(path));
    Jobs.resume();
    final ranElsewhere = await elsewhere;
    await Jobs.idle;

    // Assert
    final check = sqlite3.open(path);
    addTearDown(check.close);
    final perJob = check.select(
      'SELECT j.state, j.attempts, count(a.id) AS runs, sum(a.result = ?) AS done '
      'FROM jobs_jobs AS j LEFT JOIN jobs_attempts AS a ON a.job = j.id GROUP BY j.id',
      ['done'],
    );
    expect(perJob, hasLength(_jobs));
    for (final row in perJob) {
      expect(row['state'], 'done');
      expect(row['attempts'], 1);
      expect(row['runs'], 1);
      expect(row['done'], 1);
    }
    expect(ranElsewhere, greaterThan(0));
    expect(Scripts.started.length, greaterThan(0));
    expect(ranElsewhere + Scripts.started.length, _jobs);
    final owners = check.select('SELECT count(*) AS left FROM jobs_jobs WHERE lease_owner IS NOT NULL');
    expect(owners.single['left'], 0);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
