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
import 'package:fiber_services/testing.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../support/jobs/jobs_bed.dart';
import '../../../support/jobs/tasks/test_jobs.dart';

void main() {
  group('Jobs.isInitialized', () {
    test('is false before initialize', () {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();

      // Act
      final isInitialized = Jobs.isInitialized.value;

      // Assert
      expect(isInitialized, isFalse);
    });

    test('is true once initialize completed', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();

      // Act
      await JobsBed.start();

      // Assert
      expect(Jobs.isInitialized.value, isTrue);
    });

    test('is false again after dispose', () async {
      // Arrange
      await JobsBed.start();

      // Act
      await Jobs.dispose();

      // Assert
      expect(Jobs.isInitialized.value, isFalse);
    });

    test('emits false, true, then false over one start and stop', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      final values = <bool>[];
      final subscription = Jobs.isInitialized.stream.listen(values.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await JobsBed.start();
      await pumpEventQueue();
      await Jobs.dispose();
      await pumpEventQueue();

      // Assert
      expect(values, [false, true, false]);
    });

    test('stays false when initialize fails', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      addTearDown(Jobs.dispose);
      final values = <bool>[];
      final subscription = Jobs.isInitialized.stream.listen(values.add);
      addTearDown(subscription.cancel);
      final closed = sqlite3.openInMemory()..close();

      // Act
      try {
        await startJobsForTest(registry: TestJobs.registry, database: closed);
      } on JobsException {
        await pumpEventQueue();
      }

      // Assert
      expect(Jobs.isInitialized.value, isFalse);
      expect(values, [false]);
    });
  });
}
