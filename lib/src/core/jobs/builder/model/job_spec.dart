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

import 'package:fiber_services/src/core/jobs/annotation/job_runner.dart';
import 'package:fiber_services/src/core/jobs/builder/model/param_spec.dart';
import 'package:fiber_services/src/core/jobs/builder/model/type_reference.dart';

/// What the registry needs to know of one `@Job` class.
final class JobSpec {
  /// The name of the task class.
  final String className;

  /// The library that declares it.
  final String libraryUri;

  /// The name of `@Job`.
  final String name;

  /// Where its attempts run.
  final JobRunner runner;

  /// How long after each run it runs again, `null` for a job that runs
  /// once.
  final Duration? every;

  /// The parameters of its constructor, in their order.
  final List<ParamSpec> params;

  /// The enums, extension types and converters its fields name.
  final Set<TypeReference> types;

  /// The class [className] of [libraryUri], stored under [name], run by
  /// [runner] and again [every] that long when given, whose constructor
  /// takes [params] and whose fields name [types].
  const JobSpec({
    required this.className,
    required this.libraryUri,
    required this.name,
    required this.runner,
    required this.every,
    required this.params,
    required this.types,
  });

  /// Whether a field is kept in base64.
  bool get usesBase64 => params.any((param) => param.codec.usesBase64);
}
