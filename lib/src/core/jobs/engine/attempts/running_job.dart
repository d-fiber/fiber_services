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

import 'dart:async';

import 'package:fiber_services/src/core/jobs/host/attempt_host.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_order.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_run.dart';
import 'package:fiber_services/src/core/jobs/store/columns/attempt_id.dart';
import 'package:fiber_services/src/core/jobs/store/table/job_row.dart';
import 'package:meta/meta.dart';

/// An attempt the queue started and has not settled yet.
@internal
final class RunningJob {
  /// The job as it was when the attempt started.
  final JobRow row;

  /// The row of the attempt.
  final AttemptId attempt;

  /// Which attempt this is, from 1.
  final int number;

  /// What runs.
  final AttemptOrder order;

  /// Where it runs.
  final AttemptHost host;

  /// The attempt as its host runs it, set once the start is written.
  late final AttemptRun run;

  /// The timer of its timeout, `null` without one.
  Timer? timeout;

  /// Whether `Jobs.cancel` asked it to stop.
  bool isCancelRequested = false;
  final Completer<void> _ended = Completer<void>();

  /// The attempt [attempt] of [row], counted [number], which runs [order]
  /// on [host].
  RunningJob({
    required this.row,
    required this.attempt,
    required this.number,
    required this.order,
    required this.host,
  });

  /// Completes once the task returned or threw, and the queue read what
  /// it means.
  Future<void> get ended => _ended.future;

  /// Records that the task returned or threw.
  void markEnded() {
    if (!_ended.isCompleted) {
      _ended.complete();
    }
  }
}
