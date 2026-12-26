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

import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:meta/meta.dart';

/// What a host needs to run one attempt: the task built back on the main
/// isolate, and its stored form for a worker that builds it back again.
@internal
final class AttemptOrder {
  /// The task, built back from [params] on the main isolate.
  final JobTask task;

  /// The kind of the task, which a worker finds in its registry.
  final JobName name;

  /// The parameters of the task as the database keeps them, in JSON.
  final String params;

  /// The id of the job.
  final JobId id;

  /// Which attempt this is, from 1.
  final int attempt;

  /// The key of this run of the job, the same for each of its attempts.
  final String idempotencyKey;

  /// When the system stops the wake that runs the attempt, `null` in the
  /// app.
  final DateTime? deadline;

  /// The contract of the service of the file of the task, which
  /// `JobContext.service` reads, `null` without one.
  final Type? serviceType;

  /// The [attempt]th attempt of the job [id] in its run [idempotencyKey],
  /// whose [task] of kind [name] is stored as [params] and reads the
  /// service [serviceType].
  const AttemptOrder({
    required this.task,
    required this.name,
    required this.params,
    required this.id,
    required this.attempt,
    required this.idempotencyKey,
    this.serviceType,
    this.deadline,
  });
}
