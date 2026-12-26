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

import 'dart:isolate';

import 'package:fiber_services/src/jobs/definition/task/job_outcome.dart';
import 'package:meta/meta.dart';

/// What a worker isolate sends the main isolate.
@internal
sealed class FromWorker {
  const FromWorker();
}

/// The worker is set up, and takes its orders on [orders].
@internal
final class WorkerReady extends FromWorker {
  /// Where the worker takes its orders.
  final SendPort orders;

  /// A worker ready on [orders].
  const WorkerReady(this.orders);
}

/// The run [run] went [fraction] of the way.
@internal
final class WorkerProgress extends FromWorker {
  /// The number of the run.
  final int run;

  /// How far it went, from 0 to 1.
  final double fraction;

  /// The progress of a run.
  const WorkerProgress({required this.run, required this.fraction});
}

/// The task of the run [run] answered [outcome].
@internal
final class WorkerAnswered extends FromWorker {
  /// The number of the run.
  final int run;

  /// What the task answered.
  final JobOutcome outcome;

  /// The answer of a run.
  const WorkerAnswered({required this.run, required this.outcome});
}

/// The task of the run [run] threw an error of [type] that says
/// [message], at [stackTrace].
@internal
final class WorkerThrew extends FromWorker {
  /// The number of the run.
  final int run;

  /// The type of what the task threw.
  final String type;

  /// What it said.
  final String message;

  /// Where it threw it.
  final String stackTrace;

  /// The error of a run, in text, since what a task throws may not cross
  /// isolates.
  const WorkerThrew({required this.run, required this.type, required this.message, required this.stackTrace});
}

/// The worker caught an error of [type] that says [message], at
/// [stackTrace], that nothing else caught, and stops.
@internal
final class WorkerCrashed extends FromWorker {
  /// The type of the error.
  final String type;

  /// What it said.
  final String message;

  /// Where it was thrown.
  final String stackTrace;

  /// The error that stops a worker, in text.
  const WorkerCrashed({required this.type, required this.message, required this.stackTrace});
}
