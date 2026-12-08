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

import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
import 'package:flutter/foundation.dart';

/// What a running task knows of its job, and how it reports back.
///
/// A task that takes a while checks [isCancelled] between its steps, so
/// that a cancelled job stops early, and tells how far it went with
/// [progress] so that a screen can show it:
///
/// ```dart
/// for (var sent = 0; sent < chunks.length; sent++) {
///   if (context.isCancelled) {
///     return const JobOutcome.retry();
///   }
///   await send(chunks[sent]);
///   context.progress((sent + 1) / chunks.length);
/// }
/// ```
final class JobContext {
  /// The id of the job.
  final JobId id;

  /// Which attempt this is, from 1. A periodic job counts again from 1
  /// after each run.
  final int attempt;
  final ValueChanged<double> _onProgress;
  final Completer<void> _cancelled = Completer<void>();
  bool _isOver = false;

  /// The context of the [attempt]th attempt of the job [id].
  @internal
  JobContext({
    required this.id,
    required this.attempt,
    required this._onProgress,
  });

  /// Whether the task should stop: the job was cancelled with
  /// `Jobs.cancel`, its timeout passed, or the queue was stopped. What the
  /// task answers afterwards is ignored.
  bool get isCancelled => _cancelled.isCompleted;

  /// Completes when [isCancelled] turns true, for a task that waits on
  /// something it can abandon.
  ///
  /// ```dart
  /// await Future.any([download, context.cancelled]);
  /// ```
  Future<void> get cancelled => _cancelled.future;

  /// Tells how far the task went, from 0 to 1, read back in
  /// `JobInfo.progress`.
  ///
  /// A value out of these bounds is taken as the closest bound.
  void progress(double fraction) {
    if (_isOver || isCancelled || fraction.isNaN) return;
    _onProgress(fraction.clamp(0, 1).toDouble());
  }

  /// Asks the task to stop: [isCancelled] turns true.
  @internal
  void cancel() {
    if (!_cancelled.isCompleted) {
      _cancelled.complete();
    }
  }

  /// Ends the attempt: [progress] is ignored from now on.
  @internal
  void end() => _isOver = true;
}
