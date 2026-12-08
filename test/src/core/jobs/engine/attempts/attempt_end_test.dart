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
import 'package:fiber_services/src/core/jobs/engine/attempts/attempt_end.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each answer of a task becomes the end it stands for', () {
    // Arrange
    const outcomes = [
      JobOutcome.done(),
      JobOutcome.retry(Duration(seconds: 30)),
      JobOutcome.fail('refused'),
    ];

    // Act
    final ends = outcomes.map(AttemptEnd.answered).toList();

    // Assert
    expect(ends[0], isA<AttemptDone>());
    expect(
      ends[1],
      isA<AttemptRetried>().having(
        (end) => end.retryAfter,
        'retryAfter',
        const Duration(seconds: 30),
      ),
    );
    expect(
      ends[2],
      isA<AttemptFailed>().having(
        (end) => end.error,
        'error',
        const JobError(kind: JobErrorKind.failed, message: 'refused'),
      ),
    );
  });

  test('each setback keeps its result and its error with the attempt', () {
    // Arrange
    final setbacks = <RetryableEnd>[
      const AttemptRetried(null),
      AttemptThrew.of(
        error: const FormatException('bad'),
        stackTrace: StackTrace.empty,
      ),
      const AttemptCrashed('out of memory'),
      const AttemptTimedOut(Duration(seconds: 2)),
    ];

    // Act
    final results = setbacks.map((end) => end.result).toList();
    final errors = setbacks.map((end) => end.error).toList();

    // Assert
    expect(results, [
      JobAttemptResult.retried,
      JobAttemptResult.thrown,
      JobAttemptResult.crashed,
      JobAttemptResult.timedOut,
    ]);
    expect(errors, [
      const JobError(kind: JobErrorKind.retried),
      const JobError(
        kind: JobErrorKind.thrown,
        type: 'FormatException',
        message: 'FormatException: bad',
      ),
      const JobError(kind: JobErrorKind.crashed, message: 'out of memory'),
      const JobError(
        kind: JobErrorKind.timedOut,
        message: 'The attempt ran longer than 0:00:02.000000.',
      ),
    ]);
  });

  test('only a thrown error is logged with what was thrown', () {
    // Arrange
    final threw = AttemptThrew.of(
      error: const FormatException('bad'),
      stackTrace: StackTrace.empty,
    );
    const crashed = AttemptCrashed('out of memory');

    // Act
    final logged = [threw.thrown, crashed.thrown];

    // Assert
    expect(logged.first, isA<FormatException>());
    expect(logged.last, isNull);
    expect(crashed.retryAfter, isNull);
  });
}
