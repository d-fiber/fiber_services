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

import 'package:fiber_services/src/jobs/definition/registry/job_index.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/job_admission.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/job_request.dart';
import 'package:fiber_services/src/jobs/execution/engine/transitions/job_transitions.dart';
import 'package:fiber_services/src/jobs/model/identity/job_key.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:meta/meta.dart';

/// Puts in the queue, at each start, the periodic kinds of the registry,
/// those whose task overrides `JobTask.every`, and cancels the periodic
/// jobs that no kind schedules anymore.
///
/// A periodic job is kept under its `@Job` name as its key, so that the
/// next start finds it again: it keeps its next run and takes the interval
/// and the getters of its task of now. A periodic job whose kind lost its
/// `every` is cancelled, so that removing `every` stops it, and so is one
/// kept under a previous name of its kind, which the queue schedules again
/// under the new one. A periodic job of a name no kind knows waits, as any
/// other job of an unknown name.
@internal
final class PeriodicSchedule {
  /// The kinds of jobs the app runs.
  final JobIndex index;

  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// What lets each periodic job in.
  final JobAdmission admission;

  /// The moves of the jobs, for a periodic job cancelled.
  final JobTransitions transitions;

  /// The schedule of the periodic kinds of [index] in [store], let in by
  /// [admission], the stale ones cancelled through [transitions].
  const PeriodicSchedule({
    required this.index,
    required this.store,
    required this.admission,
    required this.transitions,
  });

  /// Cancels at [now] the periodic jobs no kind schedules anymore, then
  /// lets in each periodic kind under its name.
  ///
  /// Throws a `JobsException` when a periodic task is refused, as for a
  /// requirement this system does not report: see [JobAdmission].
  void schedule(DateTime now) {
    store.dao.transaction(() {
      for (final row in store.dao.reads.activePeriodic()) {
        if (!_isScheduled(row)) {
          transitions.end(row: row, state: JobState.cancelled, now: now);
        }
      }
    });
    for (final type in index.registry.types) {
      if (type.periodicTask case final task?) {
        if (task.every case final every?) {
          admission.admit(JobRequest.periodic(task: task, key: JobKey(type.name.value), interval: every));
        }
      }
    }
  }

  /// Whether [row] is the job a periodic kind schedules: its kind is still
  /// periodic, and it holds the name of that kind.
  bool _isScheduled(JobRow row) {
    final type = index.named(row.name);
    if (type == null) return true;
    return type.name == row.name && type.periodicTask?.every != null && row.key == JobKey(row.name.value);
  }
}
