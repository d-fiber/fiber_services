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
import 'dart:isolate';
import 'dart:ui';

import 'package:fiber_services/src/jobs/definition/options/job_workers.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_end.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_order.dart';
import 'package:fiber_services/src/jobs/execution/attempt/error_description.dart';
import 'package:fiber_services/src/jobs/execution/attempt/worker_crash.dart';
import 'package:fiber_services/src/jobs/execution/workers/isolate/run_worker.dart';
import 'package:fiber_services/src/jobs/execution/workers/messages/from_worker.dart';
import 'package:fiber_services/src/jobs/execution/workers/messages/to_worker.dart';
import 'package:fiber_services/src/jobs/execution/workers/messages/worker_start.dart';
import 'package:fiber_services/src/jobs/execution/workers/worker_run.dart';
import 'package:fiber_services_blackbox/fiber_services_blackbox.dart';
import 'package:flutter/foundation.dart';

/// One worker isolate, seen from the main isolate: it sends the worker one
/// task at a time and turns what comes back into the end of the attempt.
///
/// When the worker dies during an attempt, the attempt ends as crashed
/// with the error that stopped it, kept by `Blackbox` with its job, and
/// `onExit` lets the pool replace it. A worker that dies idle with an
/// error is kept by `Blackbox` without a job.
@internal
final class JobWorker {
  final ValueChanged<JobWorker> _onExit;
  late final RawReceivePort _replies;
  late final RawReceivePort _errors;
  late final RawReceivePort _exits;
  final Completer<void> _stopped = Completer<void>();
  Isolate? _isolate;
  SendPort? _orders;
  WorkerRun? _run;
  WorkerOrder? _waiting;
  bool _isCancelWaiting = false;
  bool _isStopping = false;
  WorkerCrash? _crash;
  int _runs = 0;
  static const WorkerCrash _silentExit = WorkerCrash(
    type: 'IsolateExit',
    message: 'The worker isolate stopped during the attempt.',
    stack: null,
  );

  /// Spawns the worker [name], building its tasks with [registry] after
  /// [setup], reaching the plugins with [token], and calling `onExit` once
  /// its isolate stopped.
  JobWorker({
    required String name,
    required JobRegistry registry,
    required JobWorkerSetup? setup,
    required RootIsolateToken? token,
    required this._onExit,
  }) {
    _replies = RawReceivePort(_receive, '$name replies');
    _errors = RawReceivePort(_failed, '$name errors');
    _exits = RawReceivePort(_exited, '$name exits');
    unawaited(
      _spawn(
        start: WorkerStart(registry: registry, setup: setup, token: token, replies: _replies.sendPort),
        name: name,
      ),
    );
  }

  /// Whether an attempt runs in it.
  bool get isBusy => _run != null;

  /// Its isolate, `null` until it is spawned.
  Isolate? get isolate => _isolate;

  /// Sends [order] to the isolate, once it is ready, and answers the run
  /// the engine follows.
  WorkerRun run({required AttemptOrder order, required ValueChanged<double> onProgress}) {
    final number = ++_runs;
    final run = WorkerRun(
      number: number,
      name: order.name,
      onProgress: onProgress,
      onCancel: () => _cancel(number),
      onStop: stop,
    );
    _run = run;
    final message = WorkerOrder(
      run: number,
      name: order.name,
      params: order.params,
      id: order.id,
      attempt: order.attempt,
      idempotencyKey: order.idempotencyKey,
      deadline: order.deadline,
    );
    if (_orders case final orders?) {
      orders.send(message);
    } else {
      _waiting = message;
    }
    return run;
  }

  /// Kills the isolate, ending its attempt, and completes once it stopped.
  Future<void> stop() {
    if (!_isStopping) {
      _isStopping = true;
      _end(const AttemptCrashed(message: 'The worker was stopped.'));
      _isolate?.kill(priority: Isolate.immediate);
    }
    return _stopped.future;
  }

  Future<void> _spawn({required WorkerStart start, required String name}) async {
    try {
      final isolate = await Isolate.spawn<WorkerStart>(
        runWorker,
        start,
        onExit: _exits.sendPort,
        onError: _errors.sendPort,
        debugName: name,
      );
      _isolate = isolate;
      if (_isStopping) {
        isolate.kill(priority: Isolate.immediate);
      }
    } on Object catch (failure, stackTrace) {
      _crash = WorkerCrash(type: '${failure.runtimeType}', message: describeError(failure), stack: '$stackTrace');
      _exited(null);
    }
  }

  void _cancel(int number) {
    if (_run?.number != number) return;
    if (_orders case final orders?) {
      orders.send(WorkerCancel(number));
    } else {
      _isCancelWaiting = true;
    }
  }

  void _receive(Object? message) {
    if (message is! FromWorker) return;
    switch (message) {
      case WorkerReady(:final orders):
        _orders = orders;
        if (_waiting case final waiting?) {
          _waiting = null;
          orders.send(waiting);
          if (_isCancelWaiting) {
            _isCancelWaiting = false;
            orders.send(WorkerCancel(waiting.run));
          }
        }
      case WorkerProgress(:final run, :final fraction):
        if (_run case final current? when current.number == run) {
          current.progress(fraction);
        }
      case WorkerAnswered(:final run, :final outcome):
        if (_run?.number == run) {
          _end(AttemptEnd.answered(outcome));
        }
      case WorkerThrew(:final run, :final type, :final message, :final stackTrace):
        if (_run?.number == run) {
          _end(
            AttemptThrew(
              thrown: '$type: $message',
              type: type,
              message: message,
              stackTrace: StackTrace.fromString(stackTrace),
            ),
          );
        }
      case WorkerCrashed(:final type, :final message, :final stackTrace):
        _crash = WorkerCrash(type: type, message: message, stack: stackTrace);
    }
  }

  void _failed(Object? message) {
    if (message case [final Object? error, final Object? stack]) {
      _crash ??= WorkerCrash(type: 'RemoteError', message: '$error', stack: stack is String ? stack : null);
    }
  }

  void _exited(Object? _) {
    if (_stopped.isCompleted) return;
    final crash = _crash;
    if (_run != null) {
      _end(AttemptCrashed(message: crash?.message ?? _silentExit.message, crash: crash ?? _silentExit));
    } else if (crash != null) {
      Blackbox.instance.recordIsolate(message: crash.message, stack: crash.stack, type: crash.type);
    }
    _isStopping = true;
    _replies.close();
    _errors.close();
    _exits.close();
    _stopped.complete();
    _onExit(this);
  }

  void _end(AttemptEnd end) {
    final run = _run;
    _run = null;
    _waiting = null;
    _isCancelWaiting = false;
    run?.finish(end);
  }
}
