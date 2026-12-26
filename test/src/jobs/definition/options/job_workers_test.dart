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

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the default options run the background tasks in up to two '
      'workers, one per processor the screens do not use', () {
    // Arrange
    final workers = const JobsOptions().workers;

    // Act
    final sizes = [1, 2, 3, 8].map(workers.sizeFor).toList();

    // Assert
    expect(workers, const JobWorkers.auto());
    expect(sizes, [1, 1, 2, 2]);
  });

  test('a count of workers is kept as given, none running on the main '
      'isolate', () {
    // Arrange
    const counts = [JobWorkers(3), JobWorkers.none(), JobWorkers(0)];

    // Act
    final sizes = counts.map((workers) => workers.sizeFor(8)).toList();

    // Assert
    expect(sizes, [3, 0, 0]);
    expect(counts.map((workers) => workers.isNone), [false, true, true]);
  });

  test('a count reads back as it is written, and only a negative one is refused', () {
    // Arrange
    const counts = [JobWorkers.auto(), JobWorkers.none(), JobWorkers(3), JobWorkers(-1)];

    // Act
    final texts = counts.map((workers) => workers.toString()).toList();

    // Assert
    expect(texts, ['JobWorkers.auto()', 'JobWorkers.none()', 'JobWorkers(3)', 'JobWorkers(-1)']);
    expect(counts.map((workers) => workers.isValid), [true, true, true, false]);
    expect(const JobWorkers(0), const JobWorkers.none());
  });
}
