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

import 'package:fiber_services/src/jobs/definition/registry/job_params.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';

/// Turns a task of type [T] into its parameters, generated for each `@Job`.
typedef JobEncode<T extends JobTask> = JobParams Function(T task);

/// Turns parameters back into a task of type [T], generated for each `@Job`.
typedef JobDecode<T extends JobTask> = T Function(JobParams params);

/// One kind of job of a registry: the task class [T], its saved [name],
/// how its fields are saved, where it runs, and the task the queue
/// schedules on its own when it is periodic.
///
/// One is generated per `@Job` class, in the part of its file under
/// `lib/gen/jobs/`; an app never writes one by hand.
final class JobType<T extends JobTask> {
  /// The name saved with these jobs.
  final JobName name;

  /// Whether these jobs run in the background, as `@Job` says.
  final bool isBackground;

  /// The task the queue schedules at each start, for a class that
  /// overrides `JobTask.every`, `null` for a kind only enqueued by hand.
  ///
  /// `Jobs.initialize` reads its `every`, and schedules the kind under its
  /// [name] when it is not `null`.
  final T? periodicTask;

  /// The contract of the service of the file that declares the task, which
  /// `JobContext.service` reads, `null` for a file without a service.
  final Type? serviceType;

  /// The names the jobs of this kind were saved under before, from
  /// `@Job(previousNames:)`, which the queue reads as [name].
  final List<JobName> previousNames;
  final JobEncode<T> _encode;
  final JobDecode<T> _decode;

  /// The kind [name] of the tasks of type [T], saved with `encode`, read
  /// back with `decode`, run in the background when [isBackground],
  /// scheduled at each start with [periodicTask] when given, and reading the
  /// service [serviceType].
  const JobType({
    required this.name,
    required this._encode,
    required this._decode,
    this.isBackground = false,
    this.periodicTask,
    this.serviceType,
    this.previousNames = const [],
  });

  /// The task class of these jobs.
  Type get taskType => T;

  /// The parameters of [task], which is a [T].
  JobParams encode(JobTask task) => _encode(task as T);

  /// The task whose parameters are [params].
  ///
  /// Throws when [params] miss a field or hold a value of another type,
  /// as after a field of the task changed its type.
  T decode(JobParams params) => _decode(params);
}
