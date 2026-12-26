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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
import 'package:flutter/foundation.dart';

/// One attempt of a job, as `Jobs.attempts(id)` lists them: when it ran
/// and how it ended.
@immutable
final class JobAttempt with Parity {
  /// Its place among the attempts of the job, from 1. A periodic job
  /// counts again from 1 after each run.
  final int number;

  /// When the attempt started, in UTC.
  final DateTime startedAt;

  /// When the attempt ended, in UTC, `null` while it runs.
  final DateTime? endedAt;

  /// How the attempt ended.
  final JobAttemptResult result;

  /// What went wrong, `null` for an attempt that runs, is done or was
  /// cancelled.
  final JobError? error;

  /// The [number]th attempt, started at [startedAt].
  const JobAttempt({required this.number, required this.startedAt, required this.result, this.endedAt, this.error});

  @override
  void props(ParityProps props) => props
    ..value(name: 'number', value: number)
    ..value(name: 'startedAt', value: startedAt)
    ..value(name: 'endedAt', value: endedAt)
    ..value(name: 'result', value: result)
    ..value(name: 'error', value: error);

  @override
  String toString() => 'JobAttempt($number, ${result.name})';
}
