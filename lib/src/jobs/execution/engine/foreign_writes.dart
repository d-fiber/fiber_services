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

import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/support/clock/jobs_clock.dart';
import 'package:fiber_services/src/jobs/support/log/try_write.dart';
import 'package:meta/meta.dart';

/// Notices what another engine wrote to the queue, such as a wake the
/// system ran while the app was in the background: the reads are told, and
/// the engine picks again.
///
/// While something follows the reads, it looks every [checkInterval]; at
/// other times only when [check] is called.
@internal
final class ForeignWrites {
  /// How often the reads look for the writes of another engine while
  /// something follows them: only when the system can wake the app.
  static const Duration checkInterval = Duration(seconds: 2);

  final JobStore _store;
  final JobsClock _clock;
  final void Function() _onChange;
  int? _dataVersion;
  Timer? _timer;
  bool _isDisposed = false;

  /// Notices the writes of another engine to the store, with the timers of
  /// the clock, and runs `onChange` after each.
  ForeignWrites({required this._store, required this._clock, required this._onChange});

  /// Looks every [checkInterval] while the reads of the store are followed.
  void followWhileFollowed() => _store.feed.onFollowed = _checkLater;

  /// Takes what the database holds now as read.
  void markRead() => _dataVersion = _store.dao.dataVersion();

  /// Reads again what another engine wrote since the last check: the reads
  /// are told, and the engine picks again.
  void check() {
    if (_isDisposed) return;
    tryWrite(
      action: 'look for the writes of another engine',
      write: () {
        final version = _store.dao.dataVersion();
        if (version == _dataVersion) return;
        _dataVersion = version;
        _store.feed.changed();
        _onChange();
      },
    );
  }

  /// Stops looking.
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
  }

  void _checkLater() {
    if (_timer != null || _isDisposed) return;
    _timer = _clock.schedule(after: checkInterval, callback: _checkWhileFollowed);
  }

  void _checkWhileFollowed() {
    _timer = null;
    if (_isDisposed || _store.feed.listenerCount == 0) return;
    check();
    _checkLater();
  }
}
