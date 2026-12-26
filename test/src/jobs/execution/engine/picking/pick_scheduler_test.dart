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

import 'package:fiber_services/src/jobs/execution/engine/picking/pick_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void _spin(Duration duration) {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < duration) {}
}

void main() {
  test('the work between two picks uses the slice, so the event loop '
      'still turns', () async {
    // Arrange
    const picks = 20;
    var picked = 0;
    int? pickedAtFirstTurn;
    late final PickScheduler scheduler;
    scheduler = PickScheduler(
      onPick: () {
        picked++;
        if (picked == picks) return;
        scheduleMicrotask(() {
          _spin(const Duration(microseconds: 1500));
          scheduler.scheduleAfterWork();
        });
      },
      isWorking: () => true,
    );
    addTearDown(scheduler.dispose);
    Timer.run(() => pickedAtFirstTurn = picked);

    // Act
    scheduler.schedule();
    while (picked < picks) {
      await Future<void>.delayed(Duration.zero);
    }

    // Assert
    expect(pickedAtFirstTurn, lessThan(5));
  });

  test('a change after a rest of the engine starts a new slice', () async {
    // Arrange
    final scheduler = PickScheduler(onPick: () {}, isWorking: () => false);
    addTearDown(scheduler.dispose);
    scheduler.schedule();
    await Future<void>.microtask(() {});
    _spin(PickScheduler.sliceBudget * 2);

    // Act
    scheduler.schedule();

    // Assert
    expect(scheduler.isYielding, isFalse);
  });

  test('a change while an attempt runs goes on with its slice', () async {
    // Arrange
    final scheduler = PickScheduler(onPick: () {}, isWorking: () => true);
    addTearDown(scheduler.dispose);
    scheduler.schedule();
    await Future<void>.microtask(() {});
    _spin(PickScheduler.sliceBudget * 2);

    // Act
    scheduler.schedule();

    // Assert
    expect(scheduler.isYielding, isTrue);
  });

  test('an attempt that ends after a turn of the event loop starts a new '
      'slice', () async {
    // Arrange
    final scheduler = PickScheduler(onPick: () {}, isWorking: () => true);
    addTearDown(scheduler.dispose);
    scheduler.schedule();
    await Future<void>.microtask(() {});
    _spin(PickScheduler.sliceBudget * 2);
    await Future<void>.delayed(Duration.zero);

    // Act
    scheduler.scheduleAfterWork();

    // Assert
    expect(scheduler.isYielding, isFalse);
  });
}
