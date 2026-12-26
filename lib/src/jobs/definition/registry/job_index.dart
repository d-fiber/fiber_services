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

import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_type.dart';
import 'package:fiber_services/src/jobs/definition/task/job_task.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:meta/meta.dart';

/// The kinds of jobs of a registry, found by task class or by name.
@internal
final class JobIndex {
  /// The registry it indexes.
  final JobRegistry registry;
  final Map<JobName, JobType<JobTask>> _byName = {};
  final Map<Type, JobType<JobTask>> _byClass = {};

  /// The index of [registry].
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.unknownJob` when two
  /// kinds share a name or a task class.
  JobIndex(this.registry) {
    for (final type in registry.types) {
      if (_byName.containsKey(type.name) || _byClass.containsKey(type.taskType)) {
        throw JobsException(
          code: JobsErrorCode.unknownJob,
          message:
              'The registry holds two jobs named ${type.name.value}, or two of '
              '${type.taskType}: join the registries of two packages only when '
              'their jobs have different names.',
        );
      }
      _byName[type.name] = type;
      _byClass[type.taskType] = type;
    }
    for (final type in registry.types) {
      for (final previous in type.previousNames) {
        if (_byName.containsKey(previous)) {
          throw JobsException(
            code: JobsErrorCode.unknownJob,
            message:
                '${previous.value}, a previous name of ${type.name.value}, names '
                'another job too: keep each name, current or previous, for one job.',
          );
        }
        _byName[previous] = type;
      }
    }
  }

  /// The kind of [task], `null` when the registry has no `@Job` of its
  /// class.
  JobType<JobTask>? typeOf(JobTask task) => _byClass[task.runtimeType];

  /// The kind named [name], or that was named [name] before, `null` when
  /// the registry has none: a job saved under such a name waits.
  JobType<JobTask>? named(JobName name) => _byName[name];
}
