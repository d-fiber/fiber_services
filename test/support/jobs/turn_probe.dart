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

/// The tasks that started on the main isolate since the last [resetStarts],
/// counted by the probe tasks themselves.
int startedTasks = 0;

/// Counts the probe tasks from zero again.
void resetStarts() => startedTasks = 0;

/// What the main event loop went through while a [TurnProbe] followed it.
final class TurnReport {
  final List<int> _startsByTurn;

  /// The longest time between two turns the probe saw.
  final Duration longestGap;

  /// A report of how many tasks started in each turn of [startsByTurn],
  /// and of the [longestGap] between two turns.
  TurnReport({required List<int> startsByTurn, required this.longestGap}) : _startsByTurn = [...startsByTurn];

  /// How many turns of the event loop the probe saw: each is a moment the
  /// engine could draw a frame.
  int get turns => _startsByTurn.length;

  /// The most tasks that started between two turns: the work the main
  /// isolate did without letting a frame through.
  int get mostStartsInOneTurn => _startsByTurn.fold(0, (most, starts) => starts > most ? starts : most);

  /// How many turns saw at least one task start: more than one means the
  /// work was split across frames.
  int get turnsWithStarts => _startsByTurn.where((starts) => starts > 0).length;

  @override
  String toString() =>
      '$turns turns, $turnsWithStarts with work, at most $mostStartsInOneTurn starts in one, longest gap '
      '${longestGap.inMicroseconds / 1000} ms';
}

/// Follows the turns of the main event loop with a timer of zero, queued
/// behind the work as the vsync of the engine would be, and counts the
/// tasks that started between two turns.
///
/// It counts turns, not time: whether the engine lets a turn through
/// between its slices does not depend on how fast the machine is.
final class TurnProbe {
  final Stopwatch _stopwatch = Stopwatch();
  final List<int> _startsByTurn = [];
  int _longestGap = 0;
  bool _isRunning = false;
  Future<void>? _loop;

  /// Starts watching, in real time.
  void start() {
    _isRunning = true;
    _stopwatch.start();
    _loop = _tick();
  }

  /// Stops watching, and reports what it saw.
  Future<TurnReport> stop() async {
    _isRunning = false;
    await _loop;
    return TurnReport(
      startsByTurn: _startsByTurn,
      longestGap: Duration(microseconds: _longestGap),
    );
  }

  Future<void> _tick() async {
    var last = _stopwatch.elapsedMicroseconds;
    var seen = startedTasks;
    while (_isRunning) {
      await Future<void>.delayed(Duration.zero);
      final now = _stopwatch.elapsedMicroseconds;
      if (now - last > _longestGap) _longestGap = now - last;
      last = now;
      _startsByTurn.add(startedTasks - seen);
      seen = startedTasks;
    }
  }
}
