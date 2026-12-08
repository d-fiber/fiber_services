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
import 'package:fiber_services/src/core/jobs/engine/admission/job_request.dart';
import 'package:fiber_services/testing.dart';

import '../../../../../support/jobs/tasks/scripted_task.dart';

JobRequest _request({
  RetryPolicy? retry,
  List<JobRequirement> requires = const [],
  Duration? interval,
}) => JobRequest(
  task: const ScriptedTask(label: 'a'),
  priority: JobPriority.normal,
  retry: retry,
  requires: requires,
  after: const [],
  unique: null,
  runAt: null,
  interval: interval,
);

Matcher _refusedWith(JobsErrorCode code) =>
    throwsA(isA<JobsException>().having((e) => e.code, 'code', code));

void main() {
  test('a request to run once takes how to run from its task', () {
    // Arrange
    const task = ScriptedTask(
      label: 'a',
      priority: JobPriority.high,
      requires: [JobRequirement.network],
      retry: RetryPolicy.none(),
      unique: JobKey('upload:1'),
    );

    // Act
    final request = JobRequest.once(
      task: task,
      after: [const JobId(3)],
      runAt: null,
    );

    // Assert
    expect(request.priority, JobPriority.high);
    expect(request.requires, [JobRequirement.network]);
    expect(request.retry, const RetryPolicy.none());
    expect(request.unique, const JobKey('upload:1'));
    expect(request.after, [const JobId(3)]);
    expect(request.interval, isNull);
  });

  test('a request keeps each job and requirement once', () {
    // Arrange
    const task = ScriptedTask(
      label: 'a',
      requires: [JobRequirement.charging, JobRequirement.charging],
    );

    // Act
    final request = JobRequest.once(
      task: task,
      after: [const JobId(3), const JobId(3), const JobId(4)],
      runAt: null,
    );

    // Assert
    expect(request.requires, [JobRequirement.charging]);
    expect(request.after, [const JobId(3), const JobId(4)]);
  });

  test('a periodic request is kept under its key, whatever key its task '
      'gives', () {
    // Arrange
    const task = ScriptedTask(label: 'a', unique: JobKey('other'));

    // Act
    final request = JobRequest.periodic(
      task: task,
      key: const JobKey('tick'),
      interval: const Duration(hours: 1),
    );

    // Assert
    expect(request.unique, const JobKey('tick'));
    expect(request.interval, const Duration(hours: 1));
    expect(request.after, isEmpty);
    expect(request.runAt, isNull);
  });

  test('a request of valid options passes its check', () {
    // Arrange
    final request = _request(
      retry: const RetryPolicy.none(),
      requires: [JobRequirement.network],
      interval: const Duration(hours: 1),
    );

    // Act
    void check() => request.checkAgainst(FakeJobRequirements());

    // Assert
    expect(check, returnsNormally);
  });

  test('a retry policy without attempts is refused', () {
    // Arrange
    final request = _request(retry: const RetryPolicy.exponential(attempts: 0));

    // Act
    void check() => request.checkAgainst(FakeJobRequirements());

    // Assert
    expect(check, _refusedWith(JobsErrorCode.invalidOptions));
  });

  test('a periodic job without a positive interval is refused', () {
    // Arrange
    final request = _request(interval: Duration.zero);

    // Act
    void check() => request.checkAgainst(FakeJobRequirements());

    // Assert
    expect(check, _refusedWith(JobsErrorCode.invalidOptions));
  });

  test('a requirement the system does not report is refused', () {
    // Arrange
    final request = _request(requires: [JobRequirement.charging]);
    final web = FakeJobRequirements(unsupported: [JobRequirement.charging]);

    // Act
    void check() => request.checkAgainst(web);

    // Assert
    expect(check, _refusedWith(JobsErrorCode.unsupportedRequirement));
  });
}
