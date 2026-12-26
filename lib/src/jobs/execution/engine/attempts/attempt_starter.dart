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

import 'dart:convert';

import 'package:fiber_services/src/jobs/definition/registry/job_index.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_params.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_host.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_order.dart';
import 'package:fiber_services/src/jobs/execution/attempt/error_description.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/running_job.dart';
import 'package:fiber_services/src/jobs/execution/engine/transitions/job_transitions.dart';
import 'package:fiber_services/src/jobs/execution/hosts/attempt_hosts.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error_kind.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:fiber_services/src/jobs/support/log/try_write.dart';
import 'package:flutter/foundation.dart';

/// Starts the next attempt of a ready job, after rebuilding its task.
///
/// A job whose `@Job` was renamed or removed, or whose saved parameters no
/// longer fit its task, fails at once: trying again would fail the same
/// way.
@internal
final class AttemptStarter {
  /// The kinds of jobs the app runs.
  final JobIndex index;

  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// The moves of the jobs, for a job that fails at once.
  final JobTransitions transitions;

  /// Where the attempts run.
  final AttemptHosts hosts;

  /// What runs after a job failed before its attempt.
  final VoidCallback onFailedAtOnce;

  /// When the system ends the wake the attempts run in, `null` in the app.
  final DateTime? deadline;

  /// A starter of the kinds of [index], writing to [store], running on
  /// [hosts], and calling [onFailedAtOnce] after a job failed before its
  /// attempt, in a wake that ends at [deadline] when given.
  const AttemptStarter({
    required this.index,
    required this.store,
    required this.transitions,
    required this.hosts,
    required this.onFailedAtOnce,
    this.deadline,
  });

  /// Where the next attempt of [row] runs.
  AttemptHost hostOf(JobRow row) => hosts.of(isBackground: index.named(row.name)?.isBackground ?? false);

  /// Writes the start of the next attempt of [row] on [host] at [now], and
  /// answers it, or `null` when the job failed at once instead, or another
  /// engine started it first.
  RunningJob? start({required JobRow row, required AttemptHost host, required DateTime now}) {
    final task = _taskOf(row: row, now: now);
    if (task == null) return null;
    final attempt = store.start(row: row, now: now);
    if (attempt == null) return null;
    final number = row.attempts + 1;
    return RunningJob(
      row: row,
      attempt: attempt,
      number: number,
      order: AttemptOrder(
        task: task,
        name: row.name,
        params: row.params,
        id: row.id,
        attempt: number,
        idempotencyKey: row.idempotencyKeyOrDefault,
        deadline: deadline,
        serviceType: index.named(row.name)?.serviceType,
      ),
      host: host,
    );
  }

  /// The task of [row], built back from its parameters, or `null` when it
  /// cannot be: the job failed at once when its parameters cannot be read,
  /// and waits, untouched, when no `@Job` has its name.
  JobTask? _taskOf({required JobRow row, required DateTime now}) {
    final type = index.named(row.name);
    if (type == null) return null;
    try {
      return type.decode(JobParams(jsonDecode(row.params) as Map<String, Object?>));
    } on Object catch (failure) {
      _failAtOnce(
        row: row,
        error: JobError(
          kind: JobErrorKind.undecodable,
          type: '${failure.runtimeType}',
          message: describeError(failure),
        ),
        now: now,
      );
      return null;
    }
  }

  void _failAtOnce({required JobRow row, required JobError error, required DateTime now}) {
    row.log.failed(error: error);
    tryWrite(
      action: 'fail a job',
      write: () {
        store.dao.transaction(() => transitions.end(row: row, state: JobState.failed, now: now, error: error));
      },
    );
    onFailedAtOnce();
  }
}
