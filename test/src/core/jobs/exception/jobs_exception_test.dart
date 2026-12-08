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
  test('an exception says its code and its message', () {
    // Arrange
    const failure = JobsException.notInitialized();

    // Act
    final text = '$failure';

    // Assert
    expect(failure.code, JobsErrorCode.notInitialized);
    expect(text, startsWith('JobsException(notInitialized): The jobs'));
    expect(failure.cause, isNull);
  });

  test('a failure below the queue becomes an unavailable exception', () {
    // Arrange
    const failure = FormatException('disk full');

    // Act
    final exception = JobsException.of(
      failure: failure,
      stackTrace: StackTrace.empty,
      action: 'be read',
    );

    // Assert
    expect(exception.code, JobsErrorCode.unavailable);
    expect(exception.message, 'The jobs could not be read on this device.');
    expect(exception.cause, failure);
  });

  test('an exception of the queue is kept as it is', () {
    // Arrange
    const original = JobsException.notInitialized();

    // Act
    final exception = JobsException.of(
      failure: original,
      stackTrace: StackTrace.empty,
      action: 'be read',
    );

    // Assert
    expect(exception, same(original));
  });
}
