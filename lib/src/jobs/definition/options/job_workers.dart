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
import 'dart:math';

import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';

/// A function run once in the background before the first
/// background task, to set up what those tasks share, such as an
/// HTTP client.
///
/// It must be a top-level or static function.
typedef JobWorkerSetup = FutureOr<void> Function();

/// How many background tasks, `@Job(name: 'name', isBackground: true)`, may run
/// at the same time, as `JobsOptions.workers` takes it.
///
/// The default suits most apps. Raise it for an app that processes many
/// files, or use [JobWorkers.none] to run every task next to the screens.
///
/// ```dart
/// const JobsOptions(workers: JobWorkers(3));
/// ```
@immutable
final class JobWorkers with Parity {
  final int? _count;

  /// Up to `count` background tasks at a time; 0 is [JobWorkers.none].
  const JobWorkers(int this._count);

  /// As many as the device can spare, from 1 to 2: two on a phone of four
  /// cores, one on a phone of two.
  const JobWorkers.auto() : _count = null;

  /// None: the background tasks run next to the screens, as they do on the
  /// web. Useful in a test.
  const JobWorkers.none() : _count = 0;

  /// Whether the background tasks run next to the screens.
  bool get isNone => _count == 0;

  /// Whether the count is not negative.
  bool get isValid => _count == null || _count >= 0;

  /// How many background tasks run at a time on a device of [processors]
  /// processors.
  ///
  /// ```dart
  /// const JobWorkers.auto().sizeFor(8); // 2
  /// const JobWorkers.auto().sizeFor(2); // 1
  /// ```
  int sizeFor(int processors) => _count ?? max(1, min(2, processors - 1));

  @override
  void props(ParityProps props) => props.value(name: '_count', value: _count);

  @override
  String toString() => switch (_count) {
    null => 'JobWorkers.auto()',
    0 => 'JobWorkers.none()',
    final count => 'JobWorkers($count)',
  };
}
