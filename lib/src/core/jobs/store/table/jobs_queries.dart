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
import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';

/// The reads written by hand: the jobs ready to run, the next wake-up, and
/// the chains of dependencies.
abstract interface class JobsQueries {
  /// Up to [count] queued jobs due at [now], whose requirements are none
  /// of [unmet] and whose dependencies are all done, the most urgent
  /// first, then the one due first, then the one enqueued first.
  ///
  /// It reads the jobs in the order they are picked and stops at [count],
  /// without sorting every ready job, so that a pick stays fast with ten
  /// thousand jobs ready.
  @SqlQuery(
    'SELECT j.id FROM jobs_jobs AS j '
    'INDEXED BY jobs_jobs_state_priority_next_run_at_index '
    "WHERE j.state = 'queued' AND j.next_run_at <= :now "
    'AND (j.requirements & :unmet) = 0 '
    'AND NOT EXISTS (SELECT 1 FROM jobs_dependencies AS d '
    'JOIN jobs_jobs AS p ON p.id = d.depends_on '
    "WHERE d.job = j.id AND p.state != 'done') "
    'ORDER BY j.priority, j.next_run_at, j.id LIMIT :count',
  )
  List<JobId> ready({
    required DateTime now,
    required int unmet,
    required int count,
  });

  /// The first time after [now] a queued job is due, `null` when none is.
  @SqlQuery(
    'SELECT next_run_at FROM jobs_jobs '
    "WHERE state = 'queued' AND next_run_at > :now "
    'ORDER BY next_run_at LIMIT 1',
  )
  DateTime? nextDue(DateTime now);

  /// The id of a queued job whose requirements hold [bit], `null` when
  /// none does.
  @SqlQuery(
    "SELECT id FROM jobs_jobs WHERE state = 'queued' "
    'AND (requirements & :bit) != 0 LIMIT 1',
  )
  JobId? queuedRequiring(int bit);

  /// Every job that waits for [id], directly or through other jobs.
  @SqlQuery(
    'WITH RECURSIVE waiting(id) AS ( '
    'SELECT job FROM jobs_dependencies WHERE depends_on = :id '
    'UNION SELECT d.job FROM jobs_dependencies AS d '
    'JOIN waiting ON d.depends_on = waiting.id) '
    'SELECT id FROM waiting',
  )
  List<JobId> waitingFor(JobId id);

  /// [target] when [start] waits for it, directly or through other jobs,
  /// or is it; `null` otherwise.
  @SqlQuery(
    'WITH RECURSIVE awaited(id) AS (SELECT :start '
    'UNION SELECT d.depends_on FROM jobs_dependencies AS d '
    'JOIN awaited ON d.job = awaited.id) '
    'SELECT id FROM awaited WHERE id = :target LIMIT 1',
  )
  JobId? reaches({required JobId start, required JobId target});

  /// The jobs [id] waits for that failed or were cancelled.
  @SqlQuery(
    'SELECT p.id FROM jobs_dependencies AS d '
    'JOIN jobs_jobs AS p ON p.id = d.depends_on '
    "WHERE d.job = :id AND p.state IN ('failed', 'cancelled')",
  )
  List<JobId> stoppedDependencies(JobId id);
}
