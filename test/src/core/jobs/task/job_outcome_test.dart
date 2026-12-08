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
  test('each outcome is a class of its own', () {
    // Arrange
    const outcomes = [
      JobOutcome.done(),
      JobOutcome.retry(Duration(seconds: 3)),
      JobOutcome.retry(),
      JobOutcome.fail('No.'),
    ];

    // Act
    final described = [
      for (final outcome in outcomes)
        switch (outcome) {
          JobDone() => 'done',
          JobRetry(:final after) => 'retry $after',
          JobFailure(:final reason) => 'fail $reason',
        },
    ];

    // Assert
    expect(described, [
      'done',
      'retry 0:00:03.000000',
      'retry null',
      'fail No.',
    ]);
  });

  test('a context is cancelled once, and its progress is bounded', () async {
    // Arrange
    final progress = <double>[];
    final context = JobContext(
      id: const JobId(1),
      attempt: 2,
      onProgress: progress.add,
    );

    // Act
    context
      ..progress(-1)
      ..progress(0.5)
      ..progress(double.nan)
      ..progress(2)
      ..cancel()
      ..cancel()
      ..progress(0.7);
    await context.cancelled;

    // Assert
    expect(progress, [0.0, 0.5, 1.0]);
    expect(context.isCancelled, isTrue);
    expect(context.attempt, 2);
  });

  test('a context that ended ignores its progress', () {
    // Arrange
    final progress = <double>[];
    final context = JobContext(
      id: const JobId(1),
      attempt: 1,
      onProgress: progress.add,
    );

    // Act
    context
      ..end()
      ..progress(0.5);

    // Assert
    expect(progress, isEmpty);
    expect(context.isCancelled, isFalse);
  });

  test('a task has no timeout of its own by default', () {
    // Arrange
    const task = _Task();

    // Act
    final timeout = task.timeout;

    // Assert
    expect(timeout, isNull);
  });
}

final class _Task extends JobTask {
  const _Task();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
