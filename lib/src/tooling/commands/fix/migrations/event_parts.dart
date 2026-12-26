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
import 'package:fiber_services/src/tooling/generators/events/events_builder.dart';
import 'package:fiber_services/src/tooling/shared/part_layout.dart';
import 'package:path/path.dart' as p;

/// Declares, in each hand-written file of `lib/`, what the build of its
/// events needs, so that `dart run fiber_services:fix` leaves nothing to
/// write by hand:
///
/// - the part of a file that declares an `@Event` class, at its place
///   below the imports, or in place of a part of `gen/events/` that points
///   elsewhere;
/// - no part of `gen/events/` in a file that declares no event anymore,
///   whose part the build no longer writes;
/// - the import of `lib/gen/events/events.g.dart`, which declares the
///   folders, in a file that declares an event in a folder or sends and
///   listens through a folder of `events`.
///
/// ```dart
/// import 'package:services/gen/events/events.g.dart';
///
/// part '../../gen/events/payments/payment_service.g.dart';
///
/// @Event('payment_succeeded')
/// final class PaymentSucceeded { ... }
/// ```
final class EventParts {
  /// A send or a listen through a folder of `events`, such as
  /// `events.payments.paymentSucceeded.listen(`.
  static final RegExp _eventUse = RegExp(r'(?<![\w.$])events(?:\.\w+){2,}\.(?:listen|send)\(');

  /// The root of the services package.
  final Directory directory;

  /// The fix of the package in [directory].
  const EventParts(this.directory);

  /// Fixes the hand-written files of `lib/`, and answers whether a file
  /// changed.
  bool run() {
    final lib = Directory(p.join(directory.path, 'lib'));
    if (!lib.existsSync()) return false;
    final package = _packageName();
    var isChanged = false;
    final files = [
      for (final entity in lib.listSync(recursive: true))
        if (entity is File && _isHandWritten(entity.path)) entity,
    ]..sort((first, second) => first.path.compareTo(second.path));
    for (final file in files) {
      final before = file.readAsStringSync();
      final after = fix(
        source: before,
        path: p.posix.joinAll(p.split(p.relative(file.path, from: directory.path))),
        package: package,
      );
      if (after != before) {
        file.writeAsStringSync(after);
        isChanged = true;
      }
    }
    return isChanged;
  }

  /// [source], the file at [path] relative to the root of the package
  /// [package], with its part and the import of the registry as its events
  /// need them.
  static String fix({required String source, required String path, required String package}) {
    final partPath = eventPartPath(path);
    if (partPath == null ||
        (!source.contains('Event') && !source.contains('gen/events/') && !source.contains('events.'))) {
      return source;
    }
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    final isEventFound = unit.declarations.whereType<ClassDeclaration>().any(
      (declaration) => declaration.metadata.any(_isEventAnnotation),
    );
    final withPart = _withPart(source: source, unit: unit, path: path, partPath: partPath, isEventFound: isEventFound);
    final isInFolder = isEventFound && PartLayout.foldersOf(path).isNotEmpty;
    if (!isInFolder && !_eventUse.hasMatch(withPart)) return withPart;
    return _withRegistry(source: withPart, package: package);
  }

  static bool _isEventAnnotation(Annotation annotation) {
    final name = annotation.name;
    final simple = name is PrefixedIdentifier ? name.identifier.name : name.name;
    return simple == 'Event' && annotation.constructorName == null && annotation.arguments != null;
  }

  static String _withPart({
    required String source,
    required CompilationUnit unit,
    required String path,
    required String partPath,
    required bool isEventFound,
  }) {
    final folder = p.posix.dirname(path);
    final uri = p.posix.relative(partPath, from: folder);
    final expected = p.posix.normalize(p.posix.join(folder, uri));
    final parts = unit.directives.whereType<PartDirective>().toList();
    final eventParts = [
      for (final part in parts)
        if (part.uri.stringValue case final value? when value.contains('$eventPartsFolder/')) part,
    ];
    if (!isEventFound) {
      var removed = source;
      for (final part in eventParts.reversed) {
        final end = removed.startsWith('\n', part.end) ? part.end + 1 : part.end;
        removed = removed.replaceRange(part.offset, end, '');
      }
      return removed;
    }
    for (final part in parts) {
      final value = part.uri.stringValue;
      if (value != null && p.posix.normalize(p.posix.join(folder, value)) == expected) return source;
    }
    final directive = "part '$uri';";
    if (eventParts.firstOrNull case final misplaced?) {
      return source.replaceRange(misplaced.offset, misplaced.end, directive);
    }
    if (parts.isNotEmpty) return source.replaceRange(parts.last.end, parts.last.end, '\n$directive');
    final directives = unit.directives;
    if (directives.isNotEmpty) return source.replaceRange(directives.last.end, directives.last.end, '\n\n$directive');
    final first = unit.declarations.first;
    final comment = first.documentationComment;
    final start = first.offset;
    final offset = comment != null && comment.offset < start ? comment.offset : start;
    return source.replaceRange(offset, offset, '$directive\n\n');
  }

  static String _withRegistry({required String source, required String package}) {
    final registry = 'package:$package/$eventRegistryFile';
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    final imports = unit.directives.whereType<ImportDirective>().toList();
    if (imports.any(
      (import) => import.uri.stringValue == registry || '${import.uri.stringValue}'.endsWith(eventRegistryFile),
    )) {
      return source;
    }
    final directive = "import '$registry';";
    for (final import in imports) {
      final value = import.uri.stringValue ?? '';
      if (value.startsWith('package:') && value.compareTo(registry) > 0) {
        return source.replaceRange(import.offset, import.offset, '$directive\n');
      }
    }
    final packages = imports.where((import) => '${import.uri.stringValue}'.startsWith('package:'));
    if (packages.lastOrNull case final last?) return source.replaceRange(last.end, last.end, '\n$directive');
    if (imports.lastOrNull case final last?) return source.replaceRange(last.end, last.end, '\n\n$directive');
    final offset = unit.directives.firstOrNull?.offset ?? 0;
    return source.replaceRange(offset, offset, '$directive\n\n');
  }

  String _packageName() {
    final pubspec = File(p.join(directory.path, 'pubspec.yaml'));
    if (!pubspec.existsSync()) return '';
    return RegExp(r'^name:\s*(\w+)', multiLine: true).firstMatch(pubspec.readAsStringSync())?.group(1) ?? '';
  }

  bool _isHandWritten(String path) {
    if (!path.endsWith('.dart') || path.endsWith('.g.dart')) return false;
    final segments = p.split(p.relative(path, from: directory.path));
    return segments.length < 2 || segments[1] != 'gen';
  }
}
