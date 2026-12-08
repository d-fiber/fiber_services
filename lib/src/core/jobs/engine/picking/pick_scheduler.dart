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

import 'package:flutter/foundation.dart';

/// When the engine picks the ready jobs: once after a burst of changes,
/// with a pause after [sliceBudget] of work.
///
/// The pause lets the screens draw while thousands of short jobs are
/// ready at once. The attempts of the main isolate, the writes of their
/// ends and the picks follow one another in microtasks, so no frame is
/// drawn until the scheduler pauses: a slice counts the time spent running
/// the tasks and writing their ends, not only the picks.
///
/// A new slice starts once the event loop has turned, as when an attempt
/// ends after waiting on the network or in a worker, or when a change from
/// outside the engine, such as an enqueue, comes after a rest: no attempt
/// runs and no pick ran for a while. The fake time of a widget test never
/// turns the real event loop, so the rest is what starts its slices.
@internal
final class PickScheduler {
  /// How long the engine works on the main isolate before it lets the
  /// event loop draw a frame: a quarter of a frame at 60 Hz.
  static const Duration sliceBudget = Duration(milliseconds: 4);

  /// The pause after which the engine counts as rested.
  static const Duration _rest = Duration(milliseconds: 1);
  final VoidCallback _onPick;
  final ValueGetter<bool> _isWorking;
  final Stopwatch _elapsed = Stopwatch()..start();
  int _sliceStart = 0;
  int _lastPickEnd = 0;
  bool _hasTurned = true;
  bool _isTurnWatched = false;
  bool _isScheduled = false;
  bool _isDisposed = false;
  Timer? _yield;

  /// A scheduler that runs `onPick` for each pick, and asks `isWorking`
  /// whether an attempt runs.
  PickScheduler({required this._onPick, required this._isWorking});

  /// Whether a pick waits for its microtask or its turn of the event loop.
  bool get isScheduled => _isScheduled;

  /// Whether the next pick waits for a turn of the event loop, the slice
  /// being used up.
  bool get isYielding => _yield != null;

  /// Schedules a pick after a change from outside the engine, once however
  /// many calls come before it runs.
  void schedule() {
    if (_isScheduled || _isDisposed) return;
    final now = _elapsed.elapsedMicroseconds;
    if (!_isWorking() && now - _lastPickEnd > _rest.inMicroseconds) {
      _startSlice(now);
    }
    _plan(now);
  }

  /// Schedules a pick after work of the engine, such as an attempt that
  /// ended: the time it took counts in the slice, never as a rest.
  void scheduleAfterWork() {
    if (_isScheduled || _isDisposed) return;
    _plan(_elapsed.elapsedMicroseconds);
  }

  /// Cancels the pick scheduled, and schedules none anymore.
  void dispose() {
    _isDisposed = true;
    _yield?.cancel();
    _yield = null;
  }

  /// Runs the next pick in a microtask while the slice lasts, and after a
  /// turn of the event loop once it is used up.
  void _plan(int now) {
    _isScheduled = true;
    if (_hasTurned) {
      _startSlice(now);
    }
    if (now - _sliceStart < sliceBudget.inMicroseconds) {
      scheduleMicrotask(_pick);
      return;
    }
    _yield = Timer(Duration.zero, () {
      _yield = null;
      _startSlice(_elapsed.elapsedMicroseconds);
      _pick();
    });
  }

  /// Starts a slice at [now], and watches for the next turn of the event
  /// loop, which ends it.
  ///
  /// The watch is a timer of the root zone: the fake time of a test would
  /// keep it pending, while only a real turn of the event loop matters.
  void _startSlice(int now) {
    _sliceStart = now;
    _hasTurned = false;
    if (_isTurnWatched) return;
    _isTurnWatched = true;
    Zone.root.createTimer(Duration.zero, () {
      _isTurnWatched = false;
      _hasTurned = true;
    });
  }

  void _pick() {
    _isScheduled = false;
    if (_isDisposed) return;
    _onPick();
    _lastPickEnd = _elapsed.elapsedMicroseconds;
  }
}
