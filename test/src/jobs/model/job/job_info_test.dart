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

JobInfo _info({JobState state = JobState.queued, double? progress}) => JobInfo(
  id: const JobId(1),
  name: const JobName('sync'),
  state: state,
  priority: JobPriority.normal,
  attempts: 0,
  maxAttempts: 10,
  nextRunAt: DateTime.utc(2026),
  requirements: const [JobRequirement.network],
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  progress: progress,
);

void main() {
  test('two jobs of the same values are equal', () {
    // Arrange
    final a = _info();
    final b = _info();

    // Act
    final isSame = a == b && a.hashCode == b.hashCode;

    // Assert
    expect(isSame, isTrue);
    expect(a, isNot(_info(state: JobState.running)));
    expect(a, isNot(_info(progress: 0.5)));
    expect('$a', 'JobInfo(1, sync, queued, attempts: 0/10)');
  });
}
