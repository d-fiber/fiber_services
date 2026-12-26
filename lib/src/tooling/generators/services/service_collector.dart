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

import 'dart:convert';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:build/build.dart';

import 'package:fiber_services/src/tooling/generators/events/models/event_spec.dart';
import 'package:fiber_services/src/tooling/generators/events/reading/event_reader.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/job_reader.dart';
import 'package:fiber_services/src/tooling/generators/permissions/reading/permission_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/initializer_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/preference_key_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_reader.dart';
import 'package:fiber_services/src/tooling/shared/part_layout.dart';

/// The first pass of the builder: reads the `@Service` classes of one
/// library with a [ServiceReader] and saves what the second pass needs in a
/// `.service.json`, the `@Initialize` functions of `lib/init.dart` with an
/// [InitializerReader] in `lib/init.initialize.json`, the keys of its
/// preferences with a [PreferenceKeyReader] in a `.preference.json`, and
/// its `@Job` classes in a `.job.json` and its `@Event` classes in an
/// `.event.json`, all kept in the build cache, never in the sources.
final class ServiceCollector implements Builder {
  /// The file of the `@Initialize` functions, relative to the package.
  static const String initFile = 'lib/init.dart';

  /// Reads the services of each library.
  final ServiceReader _reader;

  /// Reads the `@Initialize` functions, and refuses them outside of
  /// [initFile].
  static const InitializerReader _initializers = InitializerReader(initFile);

  /// A collector whose facades start at [root], the folder the getters of
  /// `Services` are grouped from.
  ServiceCollector(String root) : _reader = ServiceReader(root);

  @override
  Map<String, List<String>> get buildExtensions => const {
    '.dart': ['.service.json', '.initialize.json', '.preference.json', '.job.json', '.event.json', '.permission.json'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    if (!input.path.startsWith('lib/') || input.path.endsWith('.g.dart')) return;
    final source = await buildStep.readAsString(input);
    final isServicePossible = ServiceReader.isServicePossible(source);
    final isInitializerPossible = InitializerReader.isInitializerPossible(source);
    final isPreferencePossible =
        PreferenceKeyReader.isPreferencePossible(source) || ServiceReader.isServicePossible(source);
    final isJobPossible = JobReader.mayDeclare(source);
    final isEventPossible = EventReader.mayDeclare(source);
    final isPermissionUsePossible = PermissionReader.mayUse(source);
    if ((!isServicePossible &&
            !isInitializerPossible &&
            !isPreferencePossible &&
            !isJobPossible &&
            !isEventPossible &&
            !isPermissionUsePossible) ||
        !await buildStep.resolver.isLibrary(input)) {
      return;
    }
    final library = await buildStep.inputLibrary;
    if (isJobPossible) {
      final jobs = JobReader.jobClassesOf(library)
          .map(
            (element) => JobEntry(
              name: JobReader.nameOf(element) ?? '',
              className: element.name ?? '',
              libraryUri: '${library.uri}',
              previousNames: JobReader.previousNamesOf(element),
            ),
          )
          .toList();
      if (jobs.isNotEmpty) {
        await buildStep.writeAsString(
          input.changeExtension('.job.json'),
          jsonEncode(jobs.map((job) => job.toJson()).toList()),
        );
      }
    }
    if (isEventPossible) {
      final events = EventReader.eventClassesOf(library)
          .map(
            (element) => EventSpec(
              name: EventReader.nameOf(element),
              className: element.name ?? '',
              libraryUri: '${library.uri}',
              path: input.path,
              folders: PartLayout.foldersOf(input.path),
            ),
          )
          .toList();
      if (events.isNotEmpty) {
        await buildStep.writeAsString(
          input.changeExtension('.event.json'),
          jsonEncode(events.map((event) => event.toJson()).toList()),
        );
      }
    }
    if (isPreferencePossible) {
      final unit = await buildStep.resolver.compilationUnitFor(input);
      final preferences = [
        ...PreferenceKeyReader.keysOf(library: library, unit: unit, path: input.path),
        for (final part in _partsOf(unit: unit, input: input))
          ...PreferenceKeyReader.keysOf(
            library: library,
            unit: await buildStep.resolver.compilationUnitFor(part),
            path: part.path,
          ),
      ];
      if (preferences.isNotEmpty) {
        await buildStep.writeAsString(
          input.changeExtension('.preference.json'),
          jsonEncode(preferences.map((preference) => preference.toJson()).toList()),
        );
      }
    }
    if (isInitializerPossible) {
      final initializers = _initializers.initializersOf(library: library, path: input.path);
      if (initializers.isNotEmpty) {
        await buildStep.writeAsString(
          input.changeExtension('.initialize.json'),
          jsonEncode(initializers.map((initializer) => initializer.toJson()).toList()),
        );
      }
    }
    if (isPermissionUsePossible) {
      final uses = [
        if (await buildStep.resolver.astNodeFor(library.firstFragment, resolve: true) case final CompilationUnit unit)
          ...PermissionReader.usesOf(unit: unit, file: input.path),
      ];
      if (uses.isNotEmpty) {
        await buildStep.writeAsString(
          input.changeExtension('.permission.json'),
          jsonEncode(uses.map((use) => use.toJson()).toList()),
        );
      }
    }
    if (!isServicePossible) return;
    final services = _reader.servicesOf(library: library, path: input.path);
    if (services.isEmpty) return;
    await buildStep.writeAsString(
      input.changeExtension('.service.json'),
      jsonEncode(services.map((service) => service.toJson()).toList()),
    );
  }

  /// The files of the parts of [unit], the library at [input], so that a
  /// preference declared in a part is read too.
  static List<AssetId> _partsOf({required CompilationUnit unit, required AssetId input}) => [
    for (final directive in unit.directives)
      if (directive case PartDirective(uri: StringLiteral(:final stringValue?)))
        AssetId.resolve(Uri.parse(stringValue), from: input),
  ];
}
