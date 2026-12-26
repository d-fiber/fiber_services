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

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/job_spec.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/background_check.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/declaration_of.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/field_reader.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/task_class_check.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/task_use_finder.dart';
import 'package:fiber_services/src/tooling/shared/names/library_names.dart';
import 'package:fiber_services/src/tooling/shared/refusal.dart';
import 'package:source_gen/source_gen.dart';

/// Reads the `@Job` classes of a resolved library into the specs its part
/// is written from.
///
/// It refuses, with an [InvalidGenerationSourceError] that names the
/// class, a class the part could not store or build back (see
/// [checkTaskClass] and [FieldReader]), a name that is no name of a job, a
/// constructor that is not const, a periodic task (one that overrides
/// `JobTask.every`) whose constructor takes parameters, a task that asks
/// `context.service` for another type than the contract of the service of
/// its file, and a background task that names what only the main isolate
/// has (see [checkBackgroundTask]).
final class JobReader {
  /// Finds the declaration of a class.
  final DeclarationOf declarationOf;

  /// Finds `@Job`, by name so that the builder does not load the package
  /// it reads.
  static const TypeChecker _job = TypeChecker.typeNamedLiterally('Job', inPackage: 'fiber_services');

  /// `Job(`, also behind an import prefix, or a `part` directive, whose
  /// file may hold a job.
  static final RegExp _mayDeclare = RegExp(r'''\bJob\s*\(|\bpart\s+['"]''');

  /// A valid name of a job.
  static final RegExp _validName = RegExp(r'^[a-z][a-z0-9_]{0,63}$');

  /// A reader of `@Job` classes, which finds the code of each task with
  /// [declarationOf].
  const JobReader(this.declarationOf);

  /// Whether [source] may hold a `@Job`, checked as text so that a library
  /// without one is skipped cheaply.
  static bool mayDeclare(String source) => _mayDeclare.hasMatch(source);

  /// The `@Job` classes of [library], whose part declares their `JobType`.
  static List<ClassElement> jobClassesOf(LibraryElement library) => [
    for (final element in library.classes)
      if (_job.hasAnnotationOf(element)) element,
  ];

  /// The name `@Job` gives [element], `null` when it has none.
  static String? nameOf(ClassElement element) => _job.firstAnnotationOf(element)?.getField('name')?.toStringValue();

  /// The `previousNames` of the `@Job` of [element], empty without any.
  static List<String> previousNamesOf(ClassElement element) => [
    for (final name
        in _job.firstAnnotationOf(element)?.getField('previousNames')?.toListValue() ?? const <DartObject>[])
      ?name.toStringValue(),
  ];

  /// The jobs declared in [library].
  ///
  /// Throws an [InvalidGenerationSourceError] when a class cannot be a
  /// job: see [JobReader] and "Jobs" of the guide of fiber_services.
  Future<List<JobSpec>> jobsOf(LibraryElement library) async => [
    for (final element in jobClassesOf(library))
      await _specOf(
        element: element,
        annotation: ConstantReader(_job.firstAnnotationOf(element)),
        names: LibraryNames(library),
        contracts: serviceContractsOf(library),
      ),
  ];

  Future<JobSpec> _specOf({
    required ClassElement element,
    required ConstantReader annotation,
    required LibraryNames names,
    required List<InterfaceElement> contracts,
  }) async {
    final className = element.name ?? '';
    Never refuse(String reason) =>
        throw InvalidGenerationSourceError('@Job class $className $reason.', element: element);
    checkTaskClass(element: element, refuse: refuse);
    final name = _nameOf(annotation: annotation, refuse: refuse);
    final previousNames = [
      for (final previous in annotation.read('previousNames').listValue)
        _checkedName(name: previous.toStringValue() ?? '', refuse: refuse),
    ];
    if (previousNames.contains(name)) {
      refuse("keeps its own name '$name' among its previous names: list only the names it had before");
    }
    final constructor = element.unnamedConstructor;
    if (constructor == null || !constructor.isConst) {
      refuse(
        'has no const unnamed constructor, so a task could change after it '
        'was stored: write `const $className(this.field);` with final '
        'fields',
      );
    }
    final isPeriodic = isPeriodicTask(element);
    if (isPeriodic && constructor.formalParameters.isNotEmpty) {
      refuse(
        'is periodic, but its constructor takes parameters, so the queue '
        'could not build its task on its own: write `const $className();` '
        'and read what the task needs when it runs',
      );
    }
    final ownPrefix = names.ownPrefix(refuse);
    final fields = FieldReader(element: element, names: names, ownPrefix: ownPrefix, refuse: refuse);
    final params = [for (final parameter in constructor.formalParameters) fields.read(parameter)];
    final isBackground = annotation.read('isBackground').boolValue;
    final declaration = await declarationOf(element);
    final uses = TaskUseFinder();
    declaration?.accept(uses);
    if (isBackground && declaration != null) {
      checkBackgroundTask(declaration: declaration, uses: uses, refuse: refuse);
    }
    final contract = _contractOf(uses: uses, contracts: contracts, refuse: refuse);
    return JobSpec(
      className: className,
      name: name,
      isBackground: isBackground,
      isPeriodic: isPeriodic,
      ownPrefix: ownPrefix,
      params: params,
      serviceType: contract == null || isBackground ? null : names.of(element: contract, refuse: refuse),
      previousNames: previousNames,
    );
  }

  /// The contract `JobContext.service` reads for the task, `null` when its
  /// file declares no service, refused with [refuse] when the task asks for
  /// another type, or when the file declares several services and the task
  /// asks for one.
  static InterfaceElement? _contractOf({
    required TaskUseFinder uses,
    required List<InterfaceElement> contracts,
    required Refusal refuse,
  }) {
    final names = contracts.map((contract) => contract.name).join(' and ');
    for (final type in uses.services) {
      if (contracts.isEmpty) {
        refuse(
          'reads context.service<${type.getDisplayString()}>(), but its file '
          'declares no service: a job reads the service of its file only, so '
          'declare the job in the file of that service',
        );
      }
      if (contracts.length > 1) {
        refuse(
          'reads context.service, but its file declares $names: keep one '
          'service per file, so that the job knows which one is its own',
        );
      }
      if (type.element != contracts.single) {
        refuse(
          'reads context.service<${type.getDisplayString()}>(), but a job reads '
          'the service of its file only: context.service<$names>()',
        );
      }
    }
    return contracts.length == 1 ? contracts.single : null;
  }

  /// Whether [element] overrides `JobTask.every`, itself or through a class
  /// it extends, so that the queue schedules it at each start.
  static bool isPeriodicTask(ClassElement element) {
    final every = element.lookUpGetter(name: 'every', library: element.library);
    final owner = every?.enclosingElement;
    return owner != null && !(owner.name == 'JobTask' && '${owner.library?.uri}'.startsWith('package:fiber_services/'));
  }

  /// The name [annotation] gives the job, refused with [refuse] unless it
  /// is lowercase letters, digits and underscores, starting with a letter.
  static String _nameOf({required ConstantReader annotation, required Refusal refuse}) =>
      _checkedName(name: annotation.read('name').stringValue, refuse: refuse);

  /// [name], refused with [refuse] unless it is lowercase letters, digits
  /// and underscores, starting with a letter.
  static String _checkedName({required String name, required Refusal refuse}) {
    if (!_validName.hasMatch(name)) {
      refuse(
        "is named '$name', which is no name of a job: write lowercase "
        'letters, digits and underscores, starting with a letter, up to 64 '
        "characters, such as @Job('upload_photo')",
      );
    }
    return name;
  }
}
