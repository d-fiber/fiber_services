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

import 'package:fiber_services/src/jobs/models/identity/job_id.dart';
import 'package:fiber_services/src/jobs/models/identity/job_name.dart';
import 'package:meta/meta.dart';

/// What the main isolate sends a worker isolate.
@internal
sealed class ToWorker {
  const ToWorker();
}

/// Runs the [attempt]th attempt of the job [id], whose task of kind [name]
/// is stored as [params], counted [run] by its worker.
@internal
final class WorkerOrder extends ToWorker {
  /// The number of the run in its worker, which its answers carry.
  final int run;

  /// The kind of the task.
  final JobName name;

  /// The parameters of the task, in JSON.
  final String params;

  /// The id of the job.
  final JobId id;

  /// Which attempt this is, from 1.
  final int attempt;

  /// The key of the run of the job.
  final String idempotencyKey;

  /// When the wake that runs the attempt ends, `null` in the app.
  final DateTime? deadline;

  /// An order to run a task.
  const WorkerOrder({
    required this.run,
    required this.name,
    required this.params,
    required this.id,
    required this.attempt,
    required this.idempotencyKey,
    this.deadline,
  });
}

/// Cancels the context of the run [run].
@internal
final class WorkerCancel extends ToWorker {
  /// The number of the run.
  final int run;

  /// A cancel of the run [run].
  const WorkerCancel(this.run);
}
