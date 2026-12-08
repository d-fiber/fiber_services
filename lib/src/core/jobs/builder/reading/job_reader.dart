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

import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services/src/core/jobs/annotation/job_runner.dart';
import 'package:fiber_services/src/core/jobs/builder/model/job_spec.dart';
import 'package:fiber_services/src/core/jobs/builder/model/type_reference.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/background_check.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/declaration_of.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/field_reader.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/refusal.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/task_class_check.dart';
import 'package:source_gen/source_gen.dart';

/// Reads the `@Job` classes of a resolved library into the specs the
/// registry is written from.
///
/// It refuses, with an [InvalidGenerationSourceError] that names the
/// class, a class the registry could not store or build back (see
/// [checkTaskClass] and [FieldReader]), a name that is no name of a job, a
/// constructor that is not const, a periodic task whose constructor takes
/// parameters or whose interval is not positive, and a background task
/// that names what only the main isolate has (see [checkBackgroundTask]).
final class JobReader {
  /// Finds the declaration of a class.
  final DeclarationOf declarationOf;

  /// Finds `@Job`, by name so that the builder does not load the package
  /// it reads.
  static const TypeChecker _job = TypeChecker.typeNamedLiterally(
    'Job',
    inPackage: 'fiber_services',
  );

  /// `Job(` or `Job.background(`, also behind an import prefix, or a
  /// `part` directive, whose file may hold a job.
  static final RegExp _mayDeclare = RegExp(
    r'''\bJob\s*(\.\s*background\s*)?\(|\bpart\s+['"]''',
  );

  /// A valid name of a job.
  static final RegExp _validName = RegExp(r'^[a-z][a-z0-9_]{0,63}$');

  /// A reader of `@Job` classes, which finds the code of a background task
  /// with [declarationOf].
  const JobReader(this.declarationOf);

  /// Whether [source] may hold a `@Job`, checked as text so that a library
  /// without one is skipped cheaply.
  static bool mayDeclare(String source) => _mayDeclare.hasMatch(source);

  /// The jobs declared in [library].
  ///
  /// Throws an [InvalidGenerationSourceError] when a class cannot be a
  /// job: see [JobReader] and the README of the package.
  Future<List<JobSpec>> jobsOf(LibraryElement library) async => [
    for (final element in library.classes)
      if (_job.firstAnnotationOf(element) case final annotation?)
        await _specOf(element: element, annotation: ConstantReader(annotation)),
  ];

  Future<JobSpec> _specOf({
    required ClassElement element,
    required ConstantReader annotation,
  }) async {
    final className = element.name ?? '';
    Never refuse(String reason) => throw InvalidGenerationSourceError(
      '@Job class $className $reason.',
      element: element,
    );
    checkTaskClass(element: element, refuse: refuse);
    final name = _nameOf(annotation: annotation, refuse: refuse);
    final constructor = element.unnamedConstructor;
    if (constructor == null || !constructor.isConst) {
      refuse(
        'has no const unnamed constructor, so a task could change after it '
        'was stored: write `const $className(this.field);` with final '
        'fields',
      );
    }
    final every = _everyOf(annotation: annotation, refuse: refuse);
    if (every != null && constructor.formalParameters.isNotEmpty) {
      refuse(
        'is periodic, but its constructor takes parameters, so the queue '
        'could not build its task on its own: write `const $className();` '
        'and read what the task needs when it runs',
      );
    }
    final types = <TypeReference>{};
    final fields = FieldReader(element: element, types: types, refuse: refuse);
    final params = [
      for (final parameter in constructor.formalParameters)
        fields.read(parameter),
    ];
    final runner =
        JobRunner.values[annotation.read('runner').read('index').intValue];
    if (runner == JobRunner.background) {
      await checkBackgroundTask(
        element: element,
        declarationOf: declarationOf,
        refuse: refuse,
      );
    }
    return JobSpec(
      className: className,
      libraryUri: '${element.library.uri}',
      name: name,
      runner: runner,
      every: every,
      params: params,
      types: types,
    );
  }

  /// The interval [annotation] gives a periodic job, `null` for a job
  /// that runs once, refused with [refuse] unless it is positive.
  static Duration? _everyOf({
    required ConstantReader annotation,
    required Refusal refuse,
  }) {
    final every = annotation.read('every');
    if (every.isNull) return null;
    final value = every.objectValue;
    final micros =
        (value.getField('inMicroseconds') ?? value.getField('_duration'))
            ?.toIntValue();
    if (micros == null) {
      refuse(
        'runs every $value, which the builder cannot read: '
        'write a Duration such as every: Duration(hours: 6)',
      );
    }
    final interval = Duration(microseconds: micros);
    if (interval <= Duration.zero) {
      refuse(
        'runs every $interval, which is not a positive interval: write one '
        'such as every: Duration(hours: 6)',
      );
    }
    return interval;
  }

  /// The name [annotation] gives the job, refused with [refuse] unless it
  /// is lowercase letters, digits and underscores, starting with a letter.
  static String _nameOf({
    required ConstantReader annotation,
    required Refusal refuse,
  }) {
    final name = annotation.read('name').stringValue;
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
