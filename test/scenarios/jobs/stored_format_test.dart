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

import 'package:fiber_services/database.jobs.schema.g.dart';
import 'package:fiber_services/src/core/jobs/model/attempt/job_error_kind.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../support/jobs/jobs_dao_support.dart';

List<String> _columnsOf({
  required CommonDatabase database,
  required String table,
}) => [
  for (final row in database.select('PRAGMA table_info("$table")'))
    row['name'] as String,
];

void main() {
  test('the history of the tables still holds one version, of the module '
      'jobs', () {
    // Arrange
    const history = databaseHistory;

    // Act
    final versions = [for (final version in history.versions) version.version];

    // Assert
    expect(history.module, 'jobs');
    expect(versions, [1]);
  });

  test('the tables keep the names and the columns the jobs on a phone were '
      'written with', () async {
    // Arrange
    final database = sqlite3.openInMemory();

    // Act
    await openJobsDao(database);

    // Assert
    expect(_columnsOf(database: database, table: 'jobs_jobs'), [
      'id',
      'name',
      'params',
      'state',
      'priority',
      'attempts',
      'max_attempts',
      'retry_first',
      'retry_max',
      'next_run_at',
      'interval',
      'requirements',
      'key',
      'active_key',
      'error_kind',
      'error_type',
      'error_message',
      'progress',
      'created_at',
      'updated_at',
      'finished_at',
    ]);
    expect(_columnsOf(database: database, table: 'jobs_attempts'), [
      'id',
      'job',
      'number',
      'started_at',
      'ended_at',
      'result',
      'error_type',
      'error_message',
    ]);
    expect(_columnsOf(database: database, table: 'jobs_dependencies'), [
      'job',
      'depends_on',
    ]);
  });

  test('a job is written as states by name, priorities by place, '
      'requirements as a mask and times in microseconds', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await openJobsDao(database);

    // Act
    final id = dao.insert(
      draft: jobDraft(
        priority: JobPriority.low,
        requirements: [JobRequirement.network, JobRequirement.charging],
        key: const JobKey('sync'),
      ),
      after: const [],
    );

    // Assert
    final row = database.select('SELECT * FROM jobs_jobs WHERE id = ?', [
      id.value,
    ]).single;
    expect(row['name'], 'upload');
    expect(row['state'], 'queued');
    expect(row['priority'], 2);
    expect(row['requirements'], 5);
    expect(row['next_run_at'], enqueuedAt.microsecondsSinceEpoch);
    expect(row['retry_first'], const Duration(seconds: 5).inMicroseconds);
    expect(row['key'], 'sync');
    expect(row['active_key'], 'sync');
  });

  test('a job written by an earlier version of the app reads back and is '
      'picked', () async {
    // Arrange
    final database = sqlite3.openInMemory();
    final dao = await openJobsDao(database);
    final at = enqueuedAt.microsecondsSinceEpoch;

    // Act
    database.execute(
      'INSERT INTO jobs_jobs (id, name, params, state, priority, attempts, '
      'max_attempts, retry_first, retry_max, next_run_at, requirements, '
      'key, active_key, error_kind, error_message, created_at, updated_at) '
      "VALUES (41, 'upload_photo', '{\"photo\":7}', 'queued', 0, 1, 10, "
      "5000000, 3600000000, ?, 1, 'photo:7', 'photo:7', 'thrown', "
      "'Connection reset', ?, ?)",
      [at, at, at],
    );

    // Assert
    final row = requireJob(dao: dao, id: const JobId(41));
    expect(row.name, const JobName('upload_photo'));
    expect(row.params, '{"photo":7}');
    expect(row.state, JobState.queued);
    expect(row.priority, JobPriority.high);
    expect(row.attempts, 1);
    expect(row.retryMax, const Duration(hours: 1));
    expect(row.nextRunAt, enqueuedAt);
    expect(row.requirements, [JobRequirement.network]);
    expect(row.key, const JobKey('photo:7'));
    expect(row.errorKind, JobErrorKind.thrown);
    expect(row.errorMessage, 'Connection reset');
    expect(
      dao.ready(
        now: enqueuedAt,
        unmetMask: JobRequirement.charging.bit,
        limit: 4,
      ),
      [const JobId(41)],
    );
  });
}
