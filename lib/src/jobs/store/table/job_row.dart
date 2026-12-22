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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/src/jobs/models/attempt/job_error_kind.dart';
import 'package:fiber_services/src/jobs/models/identity/job_id.dart';
import 'package:fiber_services/src/jobs/models/identity/job_key.dart';
import 'package:fiber_services/src/jobs/models/identity/job_name.dart';
import 'package:fiber_services/src/jobs/models/job/job_priority.dart';
import 'package:fiber_services/src/jobs/models/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/models/job/job_state.dart';
import 'package:fiber_services/src/jobs/store/columns/requirements_converter.dart';

/// A saved job, its task as the JSON of its parameters.
///
/// [activeKey] holds the key only while the job is queued or running, so
/// that the key is unique among those jobs only; [key] keeps it after.
// Indexed in the order the queue picks jobs, and by time for the next
// wake-up, so that neither needs a sort.
@Table(
  name: 'jobs',
  indexes: [
    Index(['state', 'priority', 'nextRunAt']),
    Index(['state', 'nextRunAt']),
  ],
)
final class JobRow {
  /// The id of the row, given when it was inserted.
  @PrimaryKey.rowId()
  final JobId id;

  /// The `@Job` name of the task.
  final JobName name;

  /// The JSON of the parameters of the task.
  final String params;

  /// Where the job is in its life.
  final JobState state;

  /// How urgent the job is, kept by its place in [JobPriority], the most
  /// urgent first.
  @EnumAs.index()
  final JobPriority priority;

  /// How many attempts started.
  final int attempts;

  /// How many attempts the job gets.
  final int maxAttempts;

  /// The wait after the first failed attempt.
  final Duration retryFirst;

  /// The longest wait between two attempts.
  final Duration retryMax;

  /// When the job may run next.
  final DateTime nextRunAt;

  /// How long after each run a periodic job runs again.
  final Duration? interval;

  /// What the device must offer before an attempt starts, kept as a mask
  /// and read back in the order of [JobRequirement.values].
  @Convert(RequirementsConverter())
  final List<JobRequirement> requirements;

  /// The key given at enqueue, kept once the job ended.
  @Indexed()
  final JobKey? key;

  /// [key] while the job is queued or running, `null` once it ended.
  @Unique()
  final JobKey? activeKey;

  /// Why the last attempt did not end with done.
  final JobErrorKind? errorKind;

  /// The runtime type of what the last attempt threw.
  final String? errorType;

  /// What the last attempt threw, or the reason it failed.
  final String? errorMessage;

  /// How far the running attempt went, from 0 to 1.
  final double? progress;

  /// When the job was enqueued.
  final DateTime createdAt;

  /// When the job last changed.
  final DateTime updatedAt;

  /// When the job ended.
  final DateTime? finishedAt;

  /// The engine that runs the attempt of the job, as `<process>:<engine>`,
  /// `null` while none does.
  final String? leaseOwner;

  /// Until when [leaseOwner] holds the job; the engine pushes it back
  /// while the attempt runs.
  final DateTime? leaseUntil;

  /// How many attempts in a row the system stopped before they ended.
  @Default.value(0)
  final int interruptions;

  /// The key the task sends with what it does, the same for every attempt
  /// of a run, empty for a job saved before it existed.
  @Default.value('')
  final String idempotencyKey;

  /// The row of the job [id].
  const JobRow({
    required this.id,
    required this.name,
    required this.params,
    required this.state,
    required this.priority,
    required this.attempts,
    required this.maxAttempts,
    required this.retryFirst,
    required this.retryMax,
    required this.nextRunAt,
    required this.requirements,
    required this.createdAt,
    required this.updatedAt,
    this.interval,
    this.key,
    this.activeKey,
    this.errorKind,
    this.errorType,
    this.errorMessage,
    this.progress,
    this.finishedAt,
    this.leaseOwner,
    this.leaseUntil,
    required this.interruptions,
    required this.idempotencyKey,
  });
}
