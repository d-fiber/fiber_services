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
import 'package:fiber_services/src/core/jobs/registry/job_index.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/jobs/tasks/jobs.g.dart';
import '../../../../support/jobs/tasks/scripted_task.dart';

void main() {
  test('a kind is found by the class of its task and by its name', () {
    // Arrange
    final index = JobIndex(TestJobs.registry);

    // Act
    final byClass = index.typeOf(const ScriptedTask(label: 'a'));
    final byName = index.named(const JobName('other'));

    // Assert
    expect(byClass?.name, const JobName('scripted'));
    expect(byName?.taskType, OtherTask);
    expect(index.typeOf(const UnregisteredTask()), isNull);
    expect(index.named(const JobName('gone')), isNull);
  });

  test('a kind stores its task and builds it back', () {
    // Arrange
    final type = JobIndex(TestJobs.registry)
        .typeOf(const ScriptedTask(label: 'a'))!;

    // Act
    final params = type.encode(
      const ScriptedTask(label: 'a', limit: Duration(seconds: 2)),
    );
    final task = type.decode(params) as ScriptedTask;

    // Assert
    expect(params.json, {
      'label': 'a',
      'limit': 2000000,
      'priority': 'normal',
      'requires': 0,
      'retry': null,
      'unique': null,
    });
    expect(task.label, 'a');
    expect(task.timeout, const Duration(seconds: 2));
  });

  test('the empty registry has no kind', () {
    // Arrange
    final index = JobIndex(JobRegistry.empty);

    // Act
    final found = index.typeOf(const ScriptedTask(label: 'a'));

    // Assert
    expect(found, isNull);
  });
}
