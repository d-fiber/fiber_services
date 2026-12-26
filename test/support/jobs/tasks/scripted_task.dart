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

import 'scripts.dart';
import 'task_option_converters.dart';

part '../../../gen/jobs/support/jobs/tasks/scripted_task.g.dart';

/// A task whose attempts run the script of its [label], run as its fields
/// say, so that a test gives each job the options it needs.
@Job(name: 'scripted')
final class ScriptedTask extends JobTask {
  /// The script it runs.
  final String label;

  /// Its timeout.
  final Duration? limit;
  @override
  final JobPriority priority;
  @override
  @Convert(RequirementListConverter())
  final List<JobRequirement> requires;
  @override
  @Convert(RetryPolicyConverter())
  final RetryPolicy? retry;
  @override
  final JobKey? unique;

  /// A task running the script of [label], stopped after [limit] when
  /// given, run with [priority], once [requires] are met, retried as
  /// [retry] says, and kept unique by [unique] when given.
  const ScriptedTask({
    required this.label,
    this.limit,
    this.priority = JobPriority.normal,
    this.requires = const [],
    this.retry,
    this.unique,
  });

  @override
  Duration? get timeout => limit;

  @override
  Future<JobOutcome> run(JobContext context) => Scripts.run(label: label, context: context);
}

/// A background task whose attempts run the script of its [label], run
/// with [priority] once [requires] are met, as the system wakes run it.
@Job(name: 'scripted_background', isBackground: true)
final class BackgroundScriptedTask extends JobTask {
  /// The script it runs.
  final String label;
  @override
  final JobPriority priority;
  @override
  @Convert(RequirementListConverter())
  final List<JobRequirement> requires;

  /// A background task running the script of [label], run with
  /// [priority] once [requires] are met.
  const BackgroundScriptedTask({required this.label, this.priority = JobPriority.normal, this.requires = const []});

  @override
  Future<JobOutcome> run(JobContext context) => Scripts.run(label: label, context: context);
}

/// A second kind of job, to tell two kinds apart.
@Job(name: 'other')
final class OtherTask extends JobTask {
  /// The script it runs.
  final String label;

  /// A task running the script of [label].
  const OtherTask(this.label);

  @override
  Future<JobOutcome> run(JobContext context) => Scripts.run(label: label, context: context);
}

/// A task without parameters, which a test registry makes periodic, whose
/// attempts run the script `tick`.
@Job(name: 'tick')
final class TickTask extends JobTask {
  /// The task.
  const TickTask();

  @override
  Future<JobOutcome> run(JobContext context) => Scripts.run(label: 'tick', context: context);
}

/// A task outside the registry.
final class UnregisteredTask extends JobTask {
  /// A task no registry knows.
  const UnregisteredTask();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
