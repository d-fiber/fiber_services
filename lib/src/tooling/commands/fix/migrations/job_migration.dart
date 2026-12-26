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

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fiber_services/src/tooling/generators/jobs/jobs_builder.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/job_spec.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';
import 'package:fiber_services/src/tooling/shared/part_layout.dart';
import 'package:path/path.dart' as p;

/// Brings the jobs of a services package to the shape of fiber_services 4,
/// as `dart run fiber_services:fix` does before its quick fixes:
///
/// * `@Job('x')` becomes `@Job(name: 'x')`;
/// * `@Job.background('x')` becomes `@Job(name: 'x', isBackground: true)`;
/// * `@Job('x', every: d)` becomes `@Job(name: 'x')`, and the class gets
///   `@override Duration? get every => d;`;
/// * a file of `lib/` or `test/` that holds a `@Job` class declares its
///   part under `gen/jobs/`, below its imports;
/// * `lib/gen/jobs.g.dart` is deleted, and the files that read its
///   registry read `FiberServices.jobRegistry` of `lib/gen/services.g.dart`;
/// * a service reads and changes the jobs through `jobs`, not `Jobs`:
///   `Jobs.enqueue(task: X(...), after: a, runAt: t)` of a job of its file
///   becomes `jobs.<folders>.x.add(task: X(...), after: a, runAt: t)`, and
///   `Jobs.cancel`, `Jobs.retry`, `Jobs.pending` and the other members of
///   `JobsWriter` become `jobs.cancel`, `jobs.retry`, `jobs.pending`.
///
/// ```dart
/// final isChanged = JobMigration(Directory.current).run();
/// ```
final class JobMigration {
  /// The registry file of fiber_services 3, relative to the package.
  static const String oldRegistryFile = 'lib/gen/jobs.g.dart';

  /// The root of the services package.
  final Directory directory;

  /// The migration of the package in [directory].
  const JobMigration(this.directory);

  /// Migrates the hand-written files of `lib/` and `test/`, and answers
  /// whether a file changed.
  bool run() {
    var isChanged = false;
    final registry = _registryClass();
    for (final folder in ['lib', 'test']) {
      final root = Directory(p.join(directory.path, folder));
      if (!root.existsSync()) continue;
      final files = [
        for (final entity in root.listSync(recursive: true))
          if (entity is File && _isHandWritten(entity.path)) entity,
      ]..sort((first, second) => first.path.compareTo(second.path));
      for (final file in files) {
        final before = file.readAsStringSync();
        final after = migrate(
          source: before,
          path: p.posix.joinAll(p.split(p.relative(file.path, from: directory.path))),
          registryClass: registry,
        );
        if (after != before) {
          file.writeAsStringSync(after);
          isChanged = true;
        }
      }
    }
    final old = File(p.join(directory.path, oldRegistryFile));
    if (old.existsSync()) {
      old.deleteSync();
      isChanged = true;
    }
    return isChanged;
  }

  /// [source], the file at [path] relative to the package, in the shape of
  /// fiber_services 4. [registryClass] is the registry class fiber_services
  /// 3 generated, such as `ServicesJobs`.
  static String migrate({required String source, required String path, required String registryClass}) {
    var migrated = _migrateRegistry(source: source, registryClass: registryClass);
    migrated = _migrateAnnotations(migrated);
    migrated = _migrateFacade(source: migrated, path: path);
    return _addPart(source: migrated, path: path);
  }

  /// [source], the file at [path], with its services reading and changing
  /// the jobs through `jobs` instead of the static `Jobs`.
  static String _migrateFacade({required String source, required String path}) {
    if (!source.contains('Jobs.') || !source.contains('ServiceImpl') || jobPartPath(path) == null) return source;
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    final services = {
      for (final declaration in unit.declarations.whereType<ClassDeclaration>())
        if (_isService(declaration)) declaration.namePart.typeName.lexeme,
    };
    if (services.isEmpty) return source;
    final finder = _FacadeFinder(source: source, queues: _queuesOf(unit), folders: PartLayout.foldersOf(path));
    for (final declaration in unit.declarations) {
      final isInService = switch (declaration) {
        ClassDeclaration() => services.contains(declaration.namePart.typeName.lexeme),
        ExtensionDeclaration(:final onClause?) => switch (onClause.extendedType) {
          NamedType(:final name) => services.contains(name.lexeme),
          _ => false,
        },
        _ => false,
      };
      if (isInService) declaration.accept(finder);
    }
    return _apply(source: source, edits: finder.edits);
  }

  /// Whether [declaration] extends `ServiceImpl`.
  static bool _isService(ClassDeclaration declaration) =>
      declaration.extendsClause?.superclass.name.lexeme == 'ServiceImpl';

  /// The `@Job` classes of [unit] that are not periodic, by name, with the
  /// member that adds their tasks under `jobs`.
  static Map<String, String> _queuesOf(CompilationUnit unit) => {
    for (final declaration in unit.declarations.whereType<ClassDeclaration>())
      if (declaration.metadata.any((annotation) => _JobAnnotation.of(annotation) != null) && !_isPeriodic(declaration))
        declaration.namePart.typeName.lexeme: jobMemberNameOf(declaration.namePart.typeName.lexeme),
  };

  /// Whether [declaration] declares `every`.
  static bool _isPeriodic(ClassDeclaration declaration) {
    final body = declaration.body;
    if (body is! BlockClassBody) return false;
    return body.members.any(
      (member) => member is MethodDeclaration && member.isGetter && member.name.lexeme == 'every',
    );
  }

  /// [source] with `@Job('x')`, `@Job.background` and `every:` in their
  /// new shape.
  static String _migrateAnnotations(String source) {
    if (!source.contains('Job')) return source;
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    final edits = <_Edit>[];
    for (final declaration in unit.declarations.whereType<ClassDeclaration>()) {
      for (final annotation in declaration.metadata) {
        final shape = _JobAnnotation.of(annotation);
        if (shape == null || (!shape.isBackground && !shape.isNamePositional && shape.every == null)) continue;
        edits.add(_Edit(offset: annotation.offset, length: annotation.length, text: shape.text));
        if (shape.every case final every?) {
          edits.add(_everyGetter(declaration: declaration, every: every));
        }
      }
    }
    return _apply(source: source, edits: edits);
  }

  /// The edit that adds `every` to [declaration], below its constructors.
  static _Edit _everyGetter({required ClassDeclaration declaration, required Expression every}) {
    final body = declaration.body;
    final members = body is BlockClassBody ? body.members : const <ClassMember>[];
    final constructors = members.whereType<ConstructorDeclaration>();
    final anchor = constructors.isEmpty ? null : constructors.last;
    final value = every is InstanceCreationExpression || every is MethodInvocation
        ? 'const ${every.toSource()}'
        : '$every';
    final getter = '  @override\n  Duration? get every => $value;';
    if (anchor != null) return _Edit(offset: anchor.end, length: 0, text: '\n\n$getter');
    if (body is BlockClassBody) {
      return _Edit(offset: body.leftBracket.end, length: 0, text: '\n$getter\n${members.isEmpty ? '' : '\n'}');
    }
    return _Edit(offset: body.end - 1, length: 1, text: ' {\n$getter\n}');
  }

  /// [source] with the part of its jobs declared, when it is a file of
  /// `lib/` or `test/` that holds a `@Job` class and does not declare it yet.
  static String _addPart({required String source, required String path}) {
    final partPath = jobPartPath(path);
    if (partPath == null || !source.contains('Job')) return source;
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    final isJobFound = unit.declarations.whereType<ClassDeclaration>().any(
      (declaration) => declaration.metadata.any((annotation) => _JobAnnotation.of(annotation) != null),
    );
    if (!isJobFound) return source;
    final uri = p.posix.relative(partPath, from: p.posix.dirname(path));
    final parts = unit.directives.whereType<PartDirective>();
    final expected = p.posix.normalize(p.posix.join(p.posix.dirname(path), uri));
    final declared = [
      for (final part in parts)
        if (part.uri.stringValue case final value?) p.posix.normalize(p.posix.join(p.posix.dirname(path), value)),
    ];
    if (declared.contains(expected)) return source;
    final directive = "part '$uri';";
    if (parts.isNotEmpty) {
      return _apply(
        source: source,
        edits: [_Edit(offset: parts.last.end, length: 0, text: '\n$directive')],
      );
    }
    final directives = unit.directives;
    if (directives.isNotEmpty) {
      return _apply(
        source: source,
        edits: [_Edit(offset: directives.last.end, length: 0, text: '\n\n$directive')],
      );
    }
    final first = unit.declarations.first;
    final start = first.metadata.isEmpty ? first.firstTokenAfterCommentAndMetadata.offset : first.offset;
    final comment = first.documentationComment;
    final offset = comment != null && comment.offset < start ? comment.offset : start;
    return _apply(
      source: source,
      edits: [_Edit(offset: offset, length: 0, text: '$directive\n\n')],
    );
  }

  /// [source] reading `FiberServices.jobRegistry` of `lib/gen/services.g.dart`
  /// instead of the registry `lib/gen/jobs.g.dart` declared.
  static String _migrateRegistry({required String source, required String registryClass}) {
    if (!source.contains('gen/jobs.g.dart') && !source.contains('$registryClass.registry')) return source;
    final importPattern = RegExp(r'''^import\s+(['"])([^'"]*gen/)jobs\.g\.dart\1[^;]*;[ \t]*\n''', multiLine: true);
    final isServicesImported = RegExp(
      r'''^import\s+['"][^'"]*gen/services\.g\.dart['"]''',
      multiLine: true,
    ).hasMatch(source);
    return source
        .replaceAllMapped(importPattern, (match) {
          if (isServicesImported) return '';
          final quote = match[1];
          return 'import $quote${match[2]}services.g.dart$quote;\n';
        })
        .replaceAll(RegExp('\\b${RegExp.escape(registryClass)}\\.registry\\b'), 'FiberServices.jobRegistry');
  }

  /// The class of the registry fiber_services 3 wrote for the package:
  /// `ServicesJobs` for `services`, `MyAppJobs` for `my_app`.
  String _registryClass() {
    final pubspec = File(p.join(directory.path, 'pubspec.yaml'));
    final name = pubspec.existsSync()
        ? RegExp(r'^name:\s*(\w+)', multiLine: true).firstMatch(pubspec.readAsStringSync())?.group(1) ?? ''
        : '';
    final words = [
      for (final word in name.split('_'))
        if (word.isNotEmpty) '${word[0].toUpperCase()}${word.substring(1)}',
    ];
    return '${words.join()}Jobs';
  }

  bool _isHandWritten(String path) {
    if (!path.endsWith('.dart') || path.endsWith('.g.dart')) return false;
    final segments = p.split(p.relative(path, from: directory.path));
    return segments.length < 2 || segments[1] != 'gen';
  }

  static String _apply({required String source, required List<_Edit> edits}) {
    final sorted = [...edits]..sort((first, second) => second.offset.compareTo(first.offset));
    var result = source;
    for (final edit in sorted) {
      result = result.replaceRange(edit.offset, edit.offset + edit.length, edit.text);
    }
    return result;
  }
}

/// Finds, in the members of a service, the reads and the changes of the
/// static `Jobs` that `jobs` gives, and the edits that move them there.
final class _FacadeFinder extends RecursiveAstVisitor<void> {
  /// The members of `JobsWriter` that a service reads as `Jobs.<member>`.
  static const List<String> _members = [
    'attempts',
    'byId',
    'byKey',
    'cancel',
    'cancelled',
    'done',
    'failed',
    'isPaused',
    'ofState',
    'pause',
    'pending',
    'resume',
    'retry',
    'running',
  ];

  /// The member under `jobs` of each job of the file its services add.
  final Map<String, String> queues;

  /// The folders that lead to the jobs of the file under `jobs`.
  final List<String> folders;

  /// The file, whose arguments the edits keep as written.
  final String source;

  /// The edits found.
  final List<_Edit> edits = [];

  _FacadeFinder({required this.source, required this.queues, required this.folders});

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!node.isStatic) super.visitMethodDeclaration(node);
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    if (!node.isStatic) super.visitFieldDeclaration(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    if (target == null || !_isJobs(target)) return super.visitMethodInvocation(node);
    final name = node.methodName.name;
    if (name == 'enqueue') {
      final added = _addOf(node);
      if (added == null) return super.visitMethodInvocation(node);
      edits.add(_Edit(offset: node.offset, length: node.length, text: added));
      return;
    }
    if (_members.contains(name)) edits.add(_Edit(offset: target.offset, length: target.length, text: 'jobs'));
    super.visitMethodInvocation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.prefix.name == 'Jobs' && _members.contains(node.identifier.name)) {
      edits.add(_Edit(offset: node.prefix.offset, length: node.prefix.length, text: 'jobs'));
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    final target = node.target;
    if (target != null && _isJobs(target) && _members.contains(node.propertyName.name)) {
      edits.add(_Edit(offset: target.offset, length: target.length, text: 'jobs'));
      return;
    }
    super.visitPropertyAccess(node);
  }

  /// `jobs.<folders>.<job>.add(...)` for the `Jobs.enqueue` [node], `null`
  /// when its task is not a job of the file built in place.
  String? _addOf(MethodInvocation node) {
    Expression? task;
    final others = <String>[];
    for (final argument in node.argumentList.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'task') {
        task = argument.argumentExpression;
      } else {
        others.add(source.substring(argument.offset, argument.end));
      }
    }
    final className = switch (task) {
      InstanceCreationExpression(:final constructorName) => constructorName.type.name.lexeme,
      MethodInvocation(target: null, :final methodName) => methodName.name,
      _ => null,
    };
    final member = queues[className];
    if (task == null || member == null) return null;
    final path = ['jobs', for (final folder in folders) camelCase(folder), member].join('.');
    return '$path.add(${['task: ${source.substring(task.offset, task.end)}', ...others].join(', ')})';
  }

  /// Whether [target] names the static `Jobs`, behind an import prefix or
  /// not.
  static bool _isJobs(Expression target) => switch (target) {
    SimpleIdentifier(name: 'Jobs') => true,
    PrefixedIdentifier(identifier: SimpleIdentifier(name: 'Jobs')) => true,
    _ => false,
  };
}

/// A `@Job` annotation as fiber_services 3 wrote it.
final class _JobAnnotation {
  /// The prefix of the import of fiber_services, such as `jobs.`, or empty.
  final String prefix;

  /// The arguments to keep, as written.
  final List<String> arguments;

  /// Whether it was `@Job.background`.
  final bool isBackground;

  /// The interval of `every:`, `null` without one.
  final Expression? every;

  /// Whether the name was given without `name:`.
  final bool isNamePositional;

  const _JobAnnotation({
    required this.prefix,
    required this.arguments,
    required this.isBackground,
    required this.every,
    required this.isNamePositional,
  });

  /// The shape of [annotation], `null` when it is no `@Job`.
  static _JobAnnotation? of(Annotation annotation) {
    final name = annotation.name;
    final constructor = annotation.constructorName?.name;
    final args = annotation.arguments;
    if (args == null) return null;
    String prefix;
    bool isBackground;
    switch (name) {
      case SimpleIdentifier(name: 'Job') when constructor == null:
        prefix = '';
        isBackground = false;
      case PrefixedIdentifier(prefix: SimpleIdentifier(name: 'Job'), identifier: SimpleIdentifier(name: 'background'))
          when constructor == null:
        prefix = '';
        isBackground = true;
      case PrefixedIdentifier(prefix: SimpleIdentifier(name: final library), identifier: SimpleIdentifier(name: 'Job'))
          when constructor == null || constructor == 'background':
        prefix = '$library.';
        isBackground = constructor == 'background';
      default:
        return null;
    }
    Expression? every;
    final arguments = <String>[];
    var isNamePositional = false;
    for (final argument in args.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'every') {
        every = argument.argumentExpression;
      } else if (argument is NamedArgument) {
        arguments.add(argument.toSource());
      } else {
        isNamePositional = true;
        arguments.add('name: ${argument.toSource()}');
      }
    }
    final isAlreadyBackground = arguments.any((argument) => argument.startsWith('isBackground'));
    return _JobAnnotation(
      prefix: prefix,
      arguments: [...arguments, if (isBackground && !isAlreadyBackground) 'isBackground: true'],
      isBackground: isBackground,
      every: every,
      isNamePositional: isNamePositional,
    );
  }

  /// The annotation in the shape of fiber_services 11.
  String get text => '@${prefix}Job(${arguments.join(', ')})';
}

/// A replacement of [length] characters at [offset] with [text].
final class _Edit {
  final int offset;
  final int length;
  final String text;

  const _Edit({required this.offset, required this.length, required this.text});
}
