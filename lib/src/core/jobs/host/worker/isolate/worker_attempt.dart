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
import 'dart:convert';
import 'dart:isolate';

import 'package:fiber_services/src/core/jobs/engine/attempts/error_description.dart';
import 'package:fiber_services/src/core/jobs/exception/jobs_error_code.dart';
import 'package:fiber_services/src/core/jobs/exception/jobs_exception.dart';
import 'package:fiber_services/src/core/jobs/host/worker/messages/from_worker.dart';
import 'package:fiber_services/src/core/jobs/host/worker/messages/to_worker.dart';
import 'package:fiber_services/src/core/jobs/registry/job_index.dart';
import 'package:fiber_services/src/core/jobs/registry/job_params.dart';
import 'package:fiber_services/src/core/jobs/task/job_context.dart';
import 'package:meta/meta.dart';

/// One attempt inside a worker isolate: it builds the task back, runs it,
/// and sends its progress and its answer to the main isolate.
///
/// The progress is sent at most once per [progressInterval], the last
/// value always, so that a task reporting a thousand steps costs a few
/// writes rather than a thousand.
@internal
final class WorkerAttempt {
  /// The shortest time between two progress messages.
  static const Duration progressInterval = Duration(milliseconds: 50);

  /// What to run.
  final WorkerOrder order;

  /// The kinds of jobs.
  final JobIndex index;

  /// Where the messages go.
  final SendPort replies;
  late final JobContext _context = JobContext(
    id: order.id,
    attempt: order.attempt,
    onProgress: _progress,
  );
  final Stopwatch _sinceSent = Stopwatch();
  Timer? _pending;
  double _unsent = 0;

  /// The attempt of [order], whose task is found in [index], answering on
  /// [replies].
  WorkerAttempt({
    required this.order,
    required this.index,
    required this.replies,
  });

  /// Asks the task to stop.
  void cancel() => _context.cancel();

  /// Builds the task back, runs it, and sends what it answered or threw.
  Future<void> run() async {
    FromWorker answer;
    try {
      final type =
          index.named(order.name) ??
          (throw JobsException(
            code: JobsErrorCode.unknownJob,
            message: 'No @Job is named ${order.name.value}.',
          ));
      final task = type.decode(
        JobParams(jsonDecode(order.params) as Map<String, Object?>),
      );
      answer = WorkerAnswered(
        run: order.run,
        outcome: await task.run(_context),
      );
    } on Object catch (error, stackTrace) {
      answer = WorkerThrew(
        run: order.run,
        type: '${error.runtimeType}',
        message: describeError(error),
        stackTrace: '$stackTrace',
      );
    }
    _pending?.cancel();
    _context.end();
    replies.send(answer);
  }

  void _progress(double fraction) {
    _unsent = fraction;
    if (_pending != null) return;
    final wait = progressInterval - _sinceSent.elapsed;
    if (!_sinceSent.isRunning || wait <= Duration.zero) {
      _send();
      return;
    }
    _pending = Timer(wait, _send);
  }

  void _send() {
    _pending = null;
    _sinceSent
      ..reset()
      ..start();
    replies.send(WorkerProgress(run: order.run, fraction: _unsent));
  }
}
