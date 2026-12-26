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

import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/generated_name_error.dart';

/// The imports of the generated file that come from `fiber_services` and
/// Flutter, each one limited to the names the generated code writes, so
/// that a type of the app never meets another type of the same name.
const Map<String, List<String>> _ownImports = {
  'package:flutter/foundation.dart': ['visibleForTesting'],
  'package:fiber_services/fiber_services.dart': [
    'AnalytikaDeviceSource',
    'AnalytikaWriter',
    'BlackboxOptions',
    'Chrono',
    'ChronoMember',
    'ChronoOptions',
    'CommonDatabase',
    'DatabaseKeyStore',
    'JobRegistry',
    'JobsOptions',
    'LogDeviceSource',
    'LogOptions',
    'Observable',
    'PreferencesStorage',
    'ServiceAlreadyRegisteredError',
    'ServiceNotRegistrableError',
  ],
  'package:fiber_services/testing.dart': ['FiberServicesTestBed', 'MemoryPreferencesStorage', 'WidgetTester'],
};

/// The prefix the generated file imports `lib/init.dart` with, so that the
/// name of an `@Initialize` function never meets a name the services
/// import.
const String initializersPrefix = r'$init';

/// The owner of the names the generated code declares itself.
const String _generatedCode = 'the generated code';

/// The library of what the generated code alone calls, and the names of
/// it the generated code always writes.
const String _generated = 'package:fiber_services/generated.dart';

const List<String> _generatedNames = ['ServiceScope', 'ServiceSlot', 'ServicesStartup'];

/// The prefix of each library that declares one of [jobs], one per library
/// in the order of their URIs: the `JobType` of two libraries never meet in
/// the generated file.
Map<String, String> jobPrefixesOf(List<JobEntry> jobs) {
  final libraries = jobs.map((job) => job.libraryUri).toSet().toList()..sort();
  return {for (var index = 0; index < libraries.length; index++) libraries[index]: '\$jobs$index'};
}

/// The prefix of the library of each of [models], the models the object
/// preferences keep, one per model in the order of their names: two models
/// of the same name in two libraries never meet in the generated file.
Map<TypeReference, String> modelPrefixesOf(List<TypeReference> models) {
  final unique = <String, TypeReference>{for (final model in models) '${model.libraryUri}#${model.name}': model};
  final keys = unique.keys.toList()..sort();
  return {for (var index = 0; index < keys.length; index++) unique[keys[index]]!: '\$model$index'};
}

/// The import directives of the generated file, sorted: the libraries of
/// `fiber_services` and Flutter with the names it writes, then every library
/// that declares a type of [services], then each library of [jobs] behind
/// its prefix, the library of [initializers] behind [initializersPrefix],
/// when there are some, `traced.g.dart` with the [traced] classes, and
/// `PermissionKind` when [isUsingPermissions], and `runBackgroundJobs`
/// when [isRunningBackground].
///
/// [classNames] are the classes the generated file declares, which no type
/// can be named after either. Of the names of `fiber_services` and Flutter,
/// only those [body], the code of the file, writes are shown.
///
/// Throws a [SharedTypeNameError] when two of those types, or one of them and a name the generated code
/// imports or declares, share a name: the generated code could not tell
/// them apart.
List<String> importDirectivesOf({
  required List<ServiceSpec> services,
  required Iterable<String> classNames,
  required String body,
  Map<String, String> jobs = const {},
  List<InitializerSpec> initializers = const [],
  Map<TypeReference, String> models = const {},
  List<String> traced = const [],
  bool isUsingPermissions = false,
  bool isRunningBackground = false,
}) {
  final owners = <String, String>{
    for (final MapEntry(key: library, value: names) in _ownImports.entries)
      for (final name in names) name: library,
    for (final name in _generatedNames) name: _generated,
    for (final name in ['Services', 'FiberServices', ...classNames]) name: _generatedCode,
  };
  final libraries = <String>{};
  for (final service in services) {
    for (final reference in service.references) {
      final owner = owners.putIfAbsent(reference.name, () => reference.libraryUri);
      if (owner != reference.libraryUri) {
        throw SharedTypeNameError(service: service, reference: reference, owner: owner);
      }
      libraries.add(reference.libraryUri);
    }
  }
  final code = body.split('\n').where((line) => !line.trimLeft().startsWith('//')).join('\n');
  bool isWritten(String name) => RegExp('\\b$name\\b').hasMatch(code);
  return [
    for (final MapEntry(key: library, value: names) in _ownImports.entries)
      if (names.where(isWritten).toList() case final written when written.isNotEmpty)
        "import '$library' show ${written.join(', ')};",
    "import '$_generated' show ${[..._generatedNames, if (isUsingPermissions) 'PermissionKind', if (models.isNotEmpty) 'registerPreferenceObjectCodec', if (isRunningBackground) 'runBackgroundJobs'].join(', ')};",
    for (final library in libraries)
      if (!_ownImports.containsKey(library)) "import '$library';",
    for (final MapEntry(key: library, value: prefix) in jobs.entries) "import '$library' as $prefix;",
    if (initializers.firstOrNull case final initializer?) "import '${initializer.libraryUri}' as $initializersPrefix;",
    if (traced.isNotEmpty) "import 'traced.g.dart' show ${traced.join(', ')};",
    for (final MapEntry(key: model, value: prefix) in models.entries) "import '${model.libraryUri}' as $prefix;",
  ]..sort();
}
