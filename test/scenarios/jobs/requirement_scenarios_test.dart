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

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';

void main() {
  test('a job that needs the network waits until it is online', () async {
    // Arrange
    final requirements = FakeJobRequirements(met: []);
    await JobsBed.start(requirements: requirements);
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', requires: [JobRequirement.network]),
    );
    await Jobs.idle;
    final offline = Jobs.byId(id).value!.state;

    // Act
    requirements.set(requirement: JobRequirement.network, met: true);
    await Jobs.idle;

    // Assert
    expect(offline, JobState.queued);
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('a job without requirement runs while the network is off', () async {
    // Arrange
    await JobsBed.start(requirements: FakeJobRequirements(met: []));

    // Act
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('a job waits for every one of its requirements', () async {
    // Arrange
    final requirements = FakeJobRequirements(met: [JobRequirement.network]);
    await JobsBed.start(requirements: requirements);
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        requires: [JobRequirement.network, JobRequirement.charging],
      ),
    );
    await Jobs.idle;
    final waiting = Jobs.byId(id).value!.state;

    // Act
    requirements.set(requirement: JobRequirement.charging, met: true);
    await Jobs.idle;

    // Assert
    expect(waiting, JobState.queued);
    expect(Jobs.byId(id).value?.state, JobState.done);
  });

  test('a requirement lost again stops the next job from starting', () async {
    // Arrange
    final requirements = FakeJobRequirements();
    await JobsBed.start(requirements: requirements, paused: true);
    await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        requires: [JobRequirement.unmeteredNetwork],
      ),
    );
    await pumpEventQueue();

    // Act
    requirements.set(requirement: JobRequirement.unmeteredNetwork, met: false);
    await pumpEventQueue();
    Jobs.resume();
    await Jobs.idle;

    // Assert
    expect(Scripts.started, isEmpty);
    expect(Jobs.pending.value.single.requirements, [
      JobRequirement.unmeteredNetwork,
    ]);
  });

  test('a job lists each requirement once, in the order of the enum', () async {
    // Arrange
    await JobsBed.start(requirements: FakeJobRequirements(met: []));

    // Act
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        requires: [
          JobRequirement.charging,
          JobRequirement.network,
          JobRequirement.charging,
        ],
      ),
    );
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.requirements, [
      JobRequirement.network,
      JobRequirement.charging,
    ]);
    expect(Jobs.followedRequirements, [
      JobRequirement.network,
      JobRequirement.charging,
    ]);
  });

  test('a requirement is followed only while a queued job needs it', () async {
    // Arrange
    final requirements = FakeJobRequirements(met: []);
    await JobsBed.start(requirements: requirements);
    final before = requirements.isFollowed(JobRequirement.network);
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', requires: [JobRequirement.network]),
    );
    await Jobs.idle;
    final waiting = requirements.isFollowed(JobRequirement.network);

    // Act
    requirements.set(requirement: JobRequirement.network, met: true);
    await Jobs.idle;
    await pumpEventQueue();

    // Assert
    expect(before, isFalse);
    expect(waiting, isTrue);
    expect(Jobs.followedRequirements, isEmpty);
    expect(requirements.isFollowed(JobRequirement.network), isFalse);
  });

  test('a requirement this system does not report is refused', () async {
    // Arrange
    await JobsBed.start(
      requirements: FakeJobRequirements(unsupported: [JobRequirement.charging]),
    );

    // Act
    final enqueue = Jobs.enqueue(
      task: const ScriptedTask(label: 'a', requires: [JobRequirement.charging]),
    );

    // Assert
    await expectLater(
      enqueue,
      throwsA(
        isA<JobsException>().having(
          (failure) => failure.code,
          'code',
          JobsErrorCode.unsupportedRequirement,
        ),
      ),
    );
  });

  test('a job retried after a failure follows its requirement again', () async {
    // Arrange
    final requirements = FakeJobRequirements();
    final bed = await JobsBed.start(requirements: requirements);
    Scripts.on(
      label: 'a',
      script: (context) async => const JobOutcome.retry(Duration(seconds: 1)),
    );
    await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        requires: [JobRequirement.network],
        retry: RetryPolicy.exponential(attempts: 3),
      ),
    );
    await Jobs.idle;

    // Act
    requirements.set(requirement: JobRequirement.network, met: false);
    await bed.advance(const Duration(seconds: 5));

    // Assert
    expect(Scripts.started, ['a']);
    expect(requirements.isFollowed(JobRequirement.network), isTrue);
  });
}
