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

import 'package:fiber_services/testing.dart';

void main() {
  test('advance fires the timers due, the earliest first, at their time', () {
    // Arrange
    final clock = JobsTestClock(DateTime.utc(2026));
    final fired = <String>[];
    clock
      ..schedule(
        after: const Duration(seconds: 3),
        callback: () => fired.add('3 at ${clock.now().second}'),
      )
      ..schedule(
        after: const Duration(seconds: 1),
        callback: () => fired.add('1 at ${clock.now().second}'),
      )
      ..schedule(
        after: const Duration(seconds: 9),
        callback: () => fired.add('9'),
      );

    // Act
    clock.advance(const Duration(seconds: 5));

    // Assert
    expect(fired, ['1 at 1', '3 at 3']);
    expect(clock.now(), DateTime.utc(2026, 1, 1, 0, 0, 5));
    expect(clock.pendingTimers, 1);
  });

  test('a cancelled timer never fires', () {
    // Arrange
    final clock = JobsTestClock();
    var fired = false;
    final timer = clock.schedule(
      after: Duration.zero,
      callback: () => fired = true,
    );

    // Act
    timer.cancel();
    clock.advance(const Duration(days: 1));

    // Assert
    expect(fired, isFalse);
    expect(timer.isActive, isFalse);
    expect(timer.tick, 1);
  });

  test('a timer set while firing fires within the same advance', () {
    // Arrange
    final clock = JobsTestClock();
    final fired = <int>[];
    clock.schedule(
      after: const Duration(seconds: 1),
      callback: () {
        fired.add(1);
        clock.schedule(
          after: const Duration(seconds: 1),
          callback: () => fired.add(2),
        );
      },
    );

    // Act
    clock.advance(const Duration(seconds: 2));

    // Assert
    expect(fired, [1, 2]);
  });
}
