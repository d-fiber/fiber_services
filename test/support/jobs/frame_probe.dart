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
import 'dart:io';

/// What the main event loop went through while a [FrameProbe] watched it.
final class FrameReport {
  /// The time of one frame at 60 Hz, in microseconds.
  static const int frameMicroseconds = 16667;

  /// The time one frame may take in a test: one frame at 60 Hz on a
  /// developer machine, and half as much again on a CI runner, whose shared
  /// processors, slowed further by the coverage the CI records, run the
  /// same code two to three times slower. A task that holds the main
  /// isolate still goes far over it.
  static final Duration budget = Duration(
    microseconds: Platform.environment['CI'] == 'true'
        ? frameMicroseconds * 3 ~/ 2
        : frameMicroseconds,
  );
  final List<int> _gaps;

  /// A report of the [gaps] between two ticks of the probe, in
  /// microseconds.
  FrameReport(List<int> gaps) : _gaps = [...gaps]..sort();

  /// The longest time the main isolate could not draw a frame.
  Duration get worst => Duration(microseconds: _gaps.isEmpty ? 0 : _gaps.last);

  /// The median gap between two ticks.
  Duration get median =>
      Duration(microseconds: _gaps.isEmpty ? 0 : _gaps[_gaps.length ~/ 2]);

  /// How many frames of 60 Hz could not be drawn on time.
  int get dropped =>
      _gaps.fold(0, (dropped, gap) => dropped + gap ~/ frameMicroseconds);

  @override
  String toString() =>
      'worst ${worst.inMicroseconds / 1000} ms, median '
      '${median.inMicroseconds / 1000} ms, $dropped frames dropped over '
      '${_gaps.length} ticks';
}

/// Watches the main event loop with a timer of one millisecond, as the
/// vsync of the engine would: each gap longer than a frame is a frame the
/// app could not draw.
final class FrameProbe {
  final Stopwatch _watch = Stopwatch();
  final List<int> _gaps = [];
  bool _isRunning = false;
  Future<void>? _loop;

  /// Starts watching, in real time.
  void start() {
    _isRunning = true;
    _watch.start();
    _loop = _tick();
  }

  /// Stops watching, and reports what it saw.
  Future<FrameReport> stop() async {
    _isRunning = false;
    await _loop;
    return FrameReport(_gaps);
  }

  Future<void> _tick() async {
    var last = _watch.elapsedMicroseconds;
    while (_isRunning) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
      final now = _watch.elapsedMicroseconds;
      _gaps.add(now - last);
      last = now;
    }
  }
}
