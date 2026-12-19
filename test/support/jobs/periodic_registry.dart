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

import 'tasks/scripts.dart';
import 'tasks/test_jobs.dart';

/// The name of the kind the periodic tests schedule.
const JobName tickName = JobName('tick');

/// The key the queue gives the periodic job of [tickName].
const JobKey tickKey = JobKey('tick');

/// The task of [tickName] run again [interval] after each run, as a class
/// that overrides `every` writes it.
final class EveryTickTask extends JobTask {
  /// How long after each run it runs again, `null` for a task that runs
  /// once.
  final Duration? interval;

  /// The task, run again [interval] after each run.
  const EveryTickTask(this.interval);

  @override
  Duration? get every => interval;

  @override
  Future<JobOutcome> run(JobContext context) => Scripts.run(label: 'tick', context: context);
}

/// The task of [tickName] once its getters changed: urgent, and waiting
/// for a network.
final class UrgentTickTask extends JobTask {
  /// How long after each run it runs again.
  final Duration interval;

  /// The task, run again [interval] after each run.
  const UrgentTickTask(this.interval);

  @override
  Duration get every => interval;

  @override
  JobPriority get priority => JobPriority.high;

  @override
  List<JobRequirement> get requires => const [JobRequirement.network];

  @override
  RetryPolicy get retry => const RetryPolicy.none();

  @override
  Future<JobOutcome> run(JobContext context) => Scripts.run(label: 'tick', context: context);
}

/// The registry of the tests, its kind [tickName] scheduled with a task
/// whose `every` is [every], as the generated `JobType` of a class that
/// overrides `every` lists it.
JobRegistry tickingEvery(Duration? every) => JobRegistry([
  for (final type in TestJobs.registry.types)
    if (type.name == tickName)
      JobType<EveryTickTask>(
        name: tickName,
        encode: (_) => const JobParams(<String, Object?>{}),
        decode: (_) => EveryTickTask(every),
        periodicTask: EveryTickTask(every),
      )
    else
      type,
]);

/// The registry of the tests, its kind [tickName] enqueued by hand only, as
/// the `JobType` of a class that does not override `every`.
JobRegistry get tickingOnce => JobRegistry([
  for (final type in TestJobs.registry.types)
    if (type.name == tickName)
      JobType<EveryTickTask>(
        name: tickName,
        encode: (_) => const JobParams(<String, Object?>{}),
        decode: (_) => const EveryTickTask(null),
      )
    else
      type,
]);

/// The registry of the tests, its kind [tickName] run every [every] with
/// the task [UrgentTickTask].
JobRegistry urgentTickingEvery(Duration every) => JobRegistry([
  for (final type in TestJobs.registry.types)
    if (type.name == tickName)
      JobType<UrgentTickTask>(
        name: tickName,
        encode: (_) => const JobParams(<String, Object?>{}),
        decode: (_) => UrgentTickTask(every),
        periodicTask: UrgentTickTask(every),
      )
    else
      type,
]);

/// The registry of the tests without the kind [tickName], as after its
/// class was deleted.
JobRegistry get withoutTick => JobRegistry([
  for (final type in TestJobs.registry.types)
    if (type.name != tickName) type,
]);
