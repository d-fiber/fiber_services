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
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:fiber_services/src/jobs/support/clock/jobs_clock.dart';
import 'package:fiber_services/src/jobs/support/log/try_write.dart';
import 'package:meta/meta.dart';

/// Keeps the leases of the running attempts: every quarter of the lease, it
/// pushes back the lease of each one and stops those another engine took
/// over.
@internal
final class LeaseHeartbeat {
  final JobStore _store;
  final JobsClock _clock;
  final RunningJobs _running;
  final void Function(DateTime now) _onBeat;
  final void Function() _afterBeat;
  Timer? _timer;
  bool _isDisposed = false;

  /// The heartbeat of the running attempts, whose leases the store keeps,
  /// with the timers of the clock: `onBeat` runs within each beat, and
  /// `afterBeat` once it is written.
  LeaseHeartbeat({
    required this._store,
    required this._clock,
    required this._running,
    required this._onBeat,
    required this._afterBeat,
  });

  /// Beats a quarter of the lease from now, unless a beat is already due.
  void beatLater() {
    if (_timer != null || _isDisposed) return;
    _timer = _clock.schedule(after: _store.leaseTtl ~/ 4, callback: _beat);
  }

  /// Cancels the next beat, when no attempt runs.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Stops beating for good.
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
  }

  void _beat() {
    _timer = null;
    if (_isDisposed) return;
    final now = _clock.now();
    tryWrite(
      action: 'renew the leases',
      write: () {
        for (final running in [..._running.current]) {
          if (!_store.renew(id: running.row.id, now: now)) {
            _lose(running);
          }
        }
        _onBeat(now);
      },
    );
    if (_running.count > 0) {
      beatLater();
    }
    _afterBeat();
  }

  /// Stops [running], whose job another engine took over: what it answers
  /// is never written.
  void _lose(RunningJob running) {
    _running.remove(running);
    running.timeout?.cancel();
    running.run.cancel();
    if (!running.run.stop()) {
      _running.abandon(running);
    }
    running.row.log.leaseLost(running.number);
  }
}
