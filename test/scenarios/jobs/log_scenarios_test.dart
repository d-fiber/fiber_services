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

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

void main() {
  test('each attempt is logged under the tag of the jobs', () async {
    // Arrange
    final bed = await JobsBed.start();
    Scripts.on(
      label: 'secret-label',
      script: (context) async {
        return context.attempt == 1
            ? throw StateError('Down.')
            : const JobOutcome.done();
      },
    );

    // Act
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'secret-label',
        retry: RetryPolicy.exponential(first: Duration(seconds: 1)),
      ),
    );
    await Jobs.idle;
    await bed.advance(const Duration(seconds: 1));

    // Assert
    final entries = Logan.logs.tagged(Jobs.logTag).value.reversed.toList();
    expect(entries.map((entry) => entry.message), [
      'scripted #${id.value} queued.',
      'scripted #${id.value}: attempt 1 started.',
      'scripted #${id.value}: attempt 1 ended with thrown, next attempt in 0 s.',
      'scripted #${id.value}: attempt 2 started.',
      'scripted #${id.value}: attempt 2 done in 0 ms.',
    ]);
    expect(entries[2].severity, LogSeverity.warning);
    expect(entries[2].error?.type, 'StateError');
    expect(
      entries.where(
        (entry) => '${entry.message}${entry.data}'.contains('secret'),
      ),
      isEmpty,
    );
  });

  test('a failure for good and a cancel are logged', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async => const JobOutcome.fail('No.'),
    );
    final failed = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'b'),
      after: [failed],
    );
    await Jobs.idle;

    // Act
    final cancelled = await Jobs.enqueue(
      task: const OtherTask('c'),
      runAt: DateTime.utc(2100),
    );
    await Jobs.cancel(cancelled);

    // Assert
    final messages = Logan.logs
        .tagged(Jobs.logTag)
        .value
        .map((entry) => entry.message)
        .toList();
    expect(
      messages,
      contains('scripted #${failed.value} failed for good: failed.'),
    );
    expect(messages, contains('other #${cancelled.value} cancelled.'));
    expect(
      Logan.logs
          .tagged(Jobs.logTag)
          .value
          .firstWhere((entry) => entry.message.contains('failed for good'))
          .severity,
      LogSeverity.error,
    );
  });
}
