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

import 'package:fiber_services/src/jobs/execution/engine/attempts/running_job.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/running_jobs.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/support/log/try_write.dart';
import 'package:meta/meta.dart';

/// The progress the running attempts report, saved once per burst rather
/// than once per call of `JobContext.progress`, so that a task reporting a
/// thousand steps does not cost a thousand writes.
@internal
final class ProgressBatch {
  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// The attempts that run, whose progress is written.
  final RunningJobs running;
  final Map<RunningJob, double> _due = {};
  bool _isClosed = false;

  /// A batch written to [store], for the attempts still current in
  /// [running].
  ProgressBatch({required this.store, required this.running});

  /// Keeps [progress] for [attempt], written with the progress of the
  /// other attempts at the end of the burst.
  void add({required RunningJob attempt, required double progress}) {
    if (_isClosed || !running.isCurrent(attempt)) return;
    if (_due.isEmpty) {
      scheduleMicrotask(_write);
    }
    _due[attempt] = progress;
  }

  /// Drops the progress not written yet, and keeps no more.
  void close() {
    _isClosed = true;
    _due.clear();
  }

  void _write() {
    final due = {..._due};
    _due.clear();
    if (_isClosed) return;
    tryWrite(
      action: 'record the progress of a job',
      write: () {
        store.dao.transaction(() {
          for (final MapEntry(key: attempt, value: progress) in due.entries) {
            if (running.isCurrent(attempt)) {
              store.setProgress(id: attempt.row.id, progress: progress);
            }
          }
        });
      },
    );
  }
}
