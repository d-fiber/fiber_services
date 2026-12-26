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

import 'package:clock/clock.dart';
import 'package:fiber_blackbox/fiber_blackbox.dart';
import 'package:fiber_chrono/fiber_chrono.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_end.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_run.dart';
import 'package:fiber_services/src/jobs/execution/attempt/worker_crash.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services_chrono/fiber_services_chrono.dart';
import 'package:flutter/foundation.dart';

/// An attempt that runs in a worker isolate, as the main isolate follows
/// it.
@internal
final class WorkerRun implements AttemptRun {
  /// The number of the run in its worker.
  final int number;
  final ValueChanged<double> _onProgress;
  final VoidCallback _onCancel;
  final VoidCallback _onStop;
  final Completer<AttemptEnd> _ended = Completer<AttemptEnd>();
  bool _isClosed = false;

  @override
  late final Future<AttemptEnd> ended;

  /// The run [number] of its worker of the job [name], whose progress goes
  /// to `onProgress`, cancelled with `onCancel` and stopped with `onStop`.
  /// The run is timed as `Job.<name>` from the main isolate, from the
  /// order sent to its end.
  WorkerRun({
    required this.number,
    required JobName name,
    required this._onProgress,
    required this._onCancel,
    required this._onStop,
  }) {
    ended = _timed(name.value);
  }

  /// [_ended], timed as a job: a task that threw or a worker that died
  /// is a failed call. The error that stopped a worker is kept by
  /// `Blackbox`, with its type, its message and the call of the job.
  Future<AttemptEnd> _timed(String name) async {
    try {
      return await Chrono.instance.timeRoot(
        member: ChronoMember(service: 'Job', method: name),
        origin: CallOrigin.job,
        job: name,
        call: () async => switch (await _ended.future) {
          AttemptThrew(:final thrown, :final stackTrace) => Error.throwWithStackTrace(thrown, stackTrace),
          AttemptCrashed(:final message) => throw RemoteError(message, ''),
          final end => end,
        },
      );
    } on Object catch (error) {
      final end = await _ended.future;
      if (end case AttemptCrashed(:final crash?)) {
        _keep(crash: crash, call: FailedCall.of(error));
      }
      return end;
    }
  }

  static void _keep({required WorkerCrash crash, required FailedCall? call}) => BlackboxEngine.instance.write(
    CrashReport(
      occurredAt: clock.now(),
      kind: CrashKind.isolate,
      type: crash.type,
      message: crash.message,
      stack: crash.stack,
      isFatal: false,
      platform: CrashPlatform.current,
      call: call,
      context: DeviceSnapshots.instance.current,
    ),
  );

  /// Whether the run answered, threw, or its worker stopped.
  bool get isOver => _ended.isCompleted;

  @override
  void cancel() => _onCancel();

  @override
  bool stop() {
    _onStop();
    return true;
  }

  @override
  void close() => _isClosed = true;

  /// Records how far the task went.
  void progress(double fraction) {
    if (!_isClosed && !isOver) {
      _onProgress(fraction);
    }
  }

  /// Records how the run ended, once.
  void finish(AttemptEnd end) {
    if (!_ended.isCompleted) {
      _ended.complete(end);
    }
  }
}
