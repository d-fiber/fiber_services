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

import 'package:fiber_database/database.dart';
import 'package:fiber_services/database.jobs.tables.g.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_priority.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/core/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/core/jobs/store/jobs_dao.dart';
import 'package:fiber_services/src/core/jobs/store/table/job_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

/// The time the jobs of the tests are enqueued at.
final DateTime enqueuedAt = DateTime.utc(2026, 1, 1, 12);

/// A DAO on [database], or on a new database in memory, closed at the end
/// of the test.
Future<JobsDao> openJobsDao([CommonDatabase? database]) async {
  final dao = await JobsDao.open(
    database: database ?? sqlite3.openInMemory(),
    keys: MemoryKeyStore(),
  );
  addTearDown(dao.close);
  return dao;
}

/// The draft of a job named [name], queued unless [state] says otherwise,
/// due at [nextRunAt] or [enqueuedAt], that holds [key] while it is
/// queued or running.
JobRowDraft jobDraft({
  String name = 'upload',
  JobState state = JobState.queued,
  JobPriority priority = JobPriority.normal,
  DateTime? nextRunAt,
  List<JobRequirement> requirements = const [],
  JobKey? key,
  Duration? interval,
}) => JobRowDraft(
  name: JobName(name),
  params: '{}',
  state: state,
  priority: priority,
  attempts: 0,
  maxAttempts: 3,
  retryFirst: const Duration(seconds: 5),
  retryMax: const Duration(hours: 1),
  nextRunAt: nextRunAt ?? enqueuedAt,
  interval: interval,
  requirements: requirements,
  key: key,
  activeKey: state.isFinished ? null : key,
  createdAt: enqueuedAt,
  updatedAt: enqueuedAt,
  finishedAt: state.isFinished ? enqueuedAt : null,
);

/// The row of the job [id], which the test inserted before.
JobRow requireJob({required JobsDao dao, required JobId id}) =>
    dao.find(id) ?? (throw StateError('No job ${id.value} in the tables.'));
