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
import 'package:fiber_services/src/core/jobs/builder/model/job_spec.dart';
import 'package:fiber_services/src/core/jobs/builder/model/type_reference.dart';
import 'package:source_gen/source_gen.dart';

/// The names the generated file imports from `fiber_services`.
const List<String> _ownNames = [
  'JobName',
  'JobParams',
  'JobRegistry',
  'JobRunner',
  'JobType',
];

/// The name the generated file imports only for a background task.
const String _runnerName = 'JobRunner';

/// The library of `fiber_services` the generated file imports its names from.
const String _jobsLibrary = 'package:fiber_services/fiber_services.dart';

/// The start of the private libraries of the jobs, whose values, such as
/// `JobKey` or `JobPriority`, the app imports from [_jobsLibrary].
const String _privateLibraries = 'package:fiber_services/src/core/jobs/';

/// The import directives of the registry [registry] of [jobs], sorted: `dart:convert`
/// when a field is kept in base64, `fiber_services` with the names it writes, then
/// every library that declares a task or a type of a field.
///
/// A field whose type is a value of the jobs, such as a `JobPriority`, is
/// declared in a private library of the jobs: its name is imported from
/// `fiber_services`, which exports it.
///
/// Throws an [InvalidGenerationSourceError] when two of those types, or one
/// of them and a name the generated code declares or imports, share a name.
List<String> registryImportsOf({
  required List<JobSpec> jobs,
  required String registry,
}) {
  final owners = <String, String>{
    for (final name in _ownNames) name: _jobsLibrary,
    registry: 'the generated code',
  };
  final libraries = <String>{};
  final reexported = <String>{};
  void own(TypeReference type) {
    final library = type.libraryUri.startsWith(_privateLibraries)
        ? _jobsLibrary
        : type.libraryUri;
    final owner = owners[type.name];
    if (owner != null && owner != library) {
      throw InvalidGenerationSourceError(
        'The registry of the jobs names ${type.name} of $library, '
        'and ${type.name} of $owner: rename one of them.',
      );
    }
    owners[type.name] = library;
    if (library == _jobsLibrary) {
      reexported.add(type.name);
    } else {
      libraries.add(library);
    }
  }

  for (final job in jobs) {
    own(TypeReference(name: job.className, libraryUri: job.libraryUri));
    job.types.forEach(own);
  }
  final isBackground = jobs.any((job) => job.runner != JobRunner.main);
  final shown = {
    for (final name in _ownNames)
      if (isBackground || name != _runnerName) name,
    ...reexported,
  }.toList()..sort();
  return [
    if (jobs.any((job) => job.usesBase64)) "import 'dart:convert';",
    "import '$_jobsLibrary' show ${shown.join(', ')};",
    for (final library in libraries.toList()..sort()) "import '$library';",
  ];
}
