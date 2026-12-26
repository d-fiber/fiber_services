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

import 'package:fiber_services/src/jobs/definition/registry/job_type.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';

/// Every kind of job an app runs, which the queue needs to save a task and
/// to rebuild it at the next launch.
///
/// It is generated in `lib/gen/services.g.dart` as
/// `FiberServices.jobRegistry`, which `FiberServices.initialize()` hands to
/// the queue. A test that starts the queue alone gives it to
/// `startJobsForTest`:
///
/// ```dart
/// setUp(() => startJobsForTest(registry: FiberServices.jobRegistry));
/// ```
///
/// Two registries join into one:
///
/// ```dart
/// JobRegistry([...FiberServices.jobRegistry.types, ...other.types]);
/// ```
final class JobRegistry {
  /// A registry without any job, for an app that declares no `@Job`.
  static const JobRegistry empty = JobRegistry([]);

  /// The kinds of jobs, one per `@Job` class.
  final List<JobType<JobTask>> types;

  /// A registry of [types].
  const JobRegistry(this.types);
}
