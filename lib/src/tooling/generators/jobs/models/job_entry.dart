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

import 'package:fiber_services/src/tooling/generators/jobs/models/job_spec.dart';

/// One `@Job` class as the registry lists it: the `JobType` its part
/// declares, saved by the first pass of the builder for the second one.
final class JobEntry {
  /// The name of `@Job`.
  final String name;

  /// The name of the task class.
  final String className;

  /// The library that declares the class, whose part declares its
  /// `JobType`.
  final String libraryUri;

  /// The names of `@Job(previousNames:)`, which no other job may take.
  final List<String> previousNames;

  /// The class [className] of [libraryUri], stored under [name], and
  /// before under [previousNames].
  const JobEntry({
    required this.name,
    required this.className,
    required this.libraryUri,
    this.previousNames = const [],
  });

  /// The entry saved as [json] by [toJson].
  factory JobEntry.fromJson(Map<String, Object?> json) => JobEntry(
    name: json['name'] as String? ?? '',
    className: json['className'] as String? ?? '',
    libraryUri: json['libraryUri'] as String? ?? '',
    previousNames: [for (final name in json['previousNames'] as List<Object?>? ?? const []) ?name as String?],
  );

  /// The name of the `JobType` of the class.
  String get typeName => jobTypeNameOf(className);

  /// This entry as JSON, for [JobEntry.fromJson].
  Map<String, Object?> toJson() => {
    'name': name,
    'className': className,
    'libraryUri': libraryUri,
    if (previousNames.isNotEmpty) 'previousNames': previousNames,
  };
}
