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

import 'package:fiber_services/src/core/jobs/engine/attempts/attempt_end.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_run.dart';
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

  /// The run [number] of its worker, whose progress goes to `onProgress`,
  /// cancelled with `onCancel` and stopped with `onStop`.
  WorkerRun({
    required this.number,
    required this._onProgress,
    required this._onCancel,
    required this._onStop,
  });

  @override
  Future<AttemptEnd> get ended => _ended.future;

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
