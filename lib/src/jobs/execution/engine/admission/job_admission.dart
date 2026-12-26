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

import 'package:fiber_services/gen/database/jobs.tables.g.dart';
import 'package:fiber_services/src/jobs/definition/options/retry_policy.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_index.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_type.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/job_request.dart';
import 'package:fiber_services/src/jobs/execution/engine/transitions/dependency_failure.dart';
import 'package:fiber_services/src/jobs/execution/engine/transitions/job_transitions.dart';
import 'package:fiber_services/src/jobs/execution/requirements/requirement_follower.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/storage/schema/job_row.dart';
import 'package:fiber_services/src/jobs/support/clock/jobs_clock.dart';
import 'package:fiber_services/src/jobs/support/log/job_log.dart';
import 'package:fiber_services/src/jobs/support/random_uuid.dart';
import 'package:flutter/foundation.dart';

/// Lets a job into the queue, or back into it: `Jobs.enqueue`, the
/// periodic kinds of the registry and `Jobs.retry`, with every rule that
/// can refuse them.
///
/// A request is refused for a task without `@Job`, an option out of its
/// bounds, a requirement this system does not report, a dependency that
/// does not exist or is periodic, and a loop of dependencies. A job that
/// waits for a job already failed or cancelled is let in as cancelled. A
/// request whose key a queued or running job holds joins that job instead.
@internal
final class JobAdmission {
  /// The kinds of jobs the app runs.
  final JobIndex index;

  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// The moves of the jobs, for a job let in cancelled.
  final JobTransitions transitions;

  /// The requirements the queue follows, and which of them this system
  /// reports.
  final RequirementFollower requirements;

  /// The retry policy of a request without one.
  final RetryPolicy defaultRetry;

  /// Where the time comes from.
  final JobsClock clock;

  /// The admission of the kinds of [index] into [store], with the policy
  /// [defaultRetry] for a request without one, at the time of [clock], the
  /// requirements of the jobs let in followed by [requirements].
  const JobAdmission({
    required this.index,
    required this.store,
    required this.transitions,
    required this.requirements,
    required this.defaultRetry,
    required this.clock,
  });

  /// Keeps [request] in the queue, follows its requirements, and answers
  /// the id of its job, or of the job that already holds its key.
  ///
  /// Throws a `JobsException` when [request] is refused: see
  /// [JobAdmission].
  JobId admit(JobRequest request) {
    final type = _typeOf(request.task);
    request.checkAgainst(requirements.source);
    final now = clock.now();
    final params = jsonEncode(type.encode(request.task).json);
    final id = store.dao.transaction(() {
      if (request.unique case final key?) {
        if (store.dao.reads.active(key).get() case final existing?) {
          _join(existing: existing, request: request, now: now);
          return existing.id;
        }
      }
      return _insert(request: request, type: type, params: params, now: now);
    });
    requirements.follow(request.requires);
    JobLog(name: type.name, id: id).enqueued();
    return id;
  }

  /// Queues the failed or cancelled job [id] again, as new, and follows
  /// its requirements.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when no
  /// job has the id, `notRetryable` when it is not failed or cancelled or
  /// waits for a job that is, and `keyInUse` when another job holds its
  /// key.
  void readmit(JobId id) {
    final row = store.require(id);
    if (row.state != JobState.failed && row.state != JobState.cancelled) {
      throw JobsException(
        code: JobsErrorCode.notRetryable,
        message:
            'Job ${id.value} is ${row.state.name}: only a failed or '
            'cancelled job is retried.',
      );
    }
    final stopped = store.dao.reads.stoppedDependencies(id);
    if (stopped.isNotEmpty) {
      throw JobsException(
        code: JobsErrorCode.notRetryable,
        message:
            'Job ${id.value} waits for job ${stopped.first.value}, which '
            'failed or was cancelled: retry that job first.',
      );
    }
    if (row.key case final key? when store.dao.reads.active(key).get() != null) {
      throw JobsException(
        code: JobsErrorCode.keyInUse,
        message:
            'Job ${id.value} holds the key ${key.value}, which another '
            'queued or running job holds now: cancel that job first.',
      );
    }
    store.retry(row: row, now: clock.now());
    requirements.follow(row.requirements);
  }

  JobType<JobTask> _typeOf(JobTask task) =>
      index.typeOf(task) ??
      (throw JobsException(
        code: JobsErrorCode.unknownJob,
        message:
            '${task.runtimeType} is not among the jobs the queue was started '
            'with: annotate it with @Job, run the builder, and start the '
            'queue with FiberServices.jobRegistry of lib/gen/services.g.dart.',
      ));

  JobId _insert({
    required JobRequest request,
    required JobType<JobTask> type,
    required String params,
    required DateTime now,
  }) {
    final stopped = _stoppedAmong(request.after);
    final policy = request.retry ?? defaultRetry;
    final isStopped = stopped.isNotEmpty;
    final error = isStopped ? dependencyFailureOf(stopped.first) : null;
    return store.insert(
      draft: JobRowDraft(
        name: type.name,
        params: params,
        state: isStopped ? JobState.cancelled : JobState.queued,
        priority: request.priority,
        attempts: 0,
        maxAttempts: policy.attempts,
        retryFirst: policy.first,
        retryMax: policy.max,
        nextRunAt: request.runAt?.toUtc() ?? now,
        interval: request.interval,
        requirements: request.requires,
        key: request.unique,
        activeKey: isStopped ? null : request.unique,
        errorKind: error?.kind,
        errorMessage: error?.message,
        createdAt: now,
        updatedAt: now,
        finishedAt: isStopped ? now : null,
        idempotencyKey: randomUuid(),
      ),
      after: request.after,
    );
  }

  /// Makes the job [existing], which holds the key of [request], wait for
  /// the dependencies of [request] too while it is queued, and gives a
  /// periodic one the interval and the options of [request].
  void _join({required JobRow existing, required JobRequest request, required DateTime now}) {
    if (request.interval case final interval?) {
      _refresh(existing: existing, request: request, interval: interval, now: now);
    }
    if (request.after.isEmpty || existing.state != JobState.queued) return;
    final stopped = _stoppedAmong(request.after);
    for (final dependency in request.after) {
      if (store.dao.reads.reaches(target: existing.id, from: dependency)) {
        throw JobsException(
          code: JobsErrorCode.cycle,
          message:
              'Job ${existing.id.value} holds the key '
              '${request.unique?.value} and would wait for job '
              '${dependency.value}, which waits for it: the two jobs would '
              'never run.',
        );
      }
    }
    store.addDependencies(job: existing.id, after: request.after);
    if (stopped.isNotEmpty) {
      transitions.end(row: existing, state: JobState.cancelled, now: now);
    }
  }

  /// Gives the periodic job [existing] the [interval], priority,
  /// requirements and retry policy of [request] when one of them changed,
  /// so that a task whose getters changed runs as they say now.
  void _refresh({
    required JobRow existing,
    required JobRequest request,
    required Duration interval,
    required DateTime now,
  }) {
    final policy = request.retry ?? defaultRetry;
    final isSame =
        interval == existing.interval &&
        request.priority == existing.priority &&
        setEquals(request.requires.toSet(), existing.requirements.toSet()) &&
        policy.attempts == existing.maxAttempts &&
        policy.first == existing.retryFirst &&
        policy.max == existing.retryMax;
    if (isSame) return;
    store.setPeriodic(
      id: existing.id,
      interval: interval,
      priority: request.priority,
      requirements: request.requires,
      policy: policy,
      now: now,
    );
  }

  /// The jobs of [after] that failed or were cancelled.
  ///
  /// Throws a `JobsException` when one of [after] does not exist or is
  /// periodic.
  List<JobId> _stoppedAmong(List<JobId> after) {
    final stopped = <JobId>[];
    for (final id in after) {
      final row = store.dao.reads.key(id).get();
      if (row == null) {
        throw JobsException(
          code: JobsErrorCode.jobNotFound,
          message:
              'The job waits for job ${id.value}, which does not exist, or '
              'was deleted once it was older than keepFinishedFor.',
        );
      }
      if (row.interval != null) {
        throw JobsException(
          code: JobsErrorCode.invalidOptions,
          message:
              'The job waits for job ${id.value}, which is periodic and so '
              'never done: wait for a job that runs once.',
        );
      }
      if (row.state == JobState.failed || row.state == JobState.cancelled) {
        stopped.add(id);
      }
    }
    return stopped;
  }
}
