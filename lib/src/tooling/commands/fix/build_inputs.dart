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

import 'package:path/path.dart' as p;

/// What the build reads to write the log messages and the other parts of a
/// services package: the `part` directives of its files, its `@Job` and
/// `@Event` annotations and its groups of log messages, the classes
/// annotated with `@Log`.
///
/// Two snapshots differ when a fix created or changed a group of log
/// messages, a job or a `part`, so the generated files are out of date:
///
/// ```dart
/// final before = BuildInputs.of(Directory('lib'));
/// // ... the fixes run
/// if (!BuildInputs.of(Directory('lib')).isSameAs(before)) {
///   // run the build
/// }
/// ```
final class BuildInputs {
  /// The `part` directives and the groups of log messages of each file, by
  /// path relative to `lib/`.
  final Map<String, String> files;

  const BuildInputs._(this.files);

  /// The inputs of the hand-written files of [lib], the generated ones,
  /// in `lib/gen/` or named `*.g.dart`, left out.
  factory BuildInputs.of(Directory lib) {
    final files = <String, String>{};
    if (!lib.existsSync()) return BuildInputs._(files);
    final paths = <String>[
      for (final entity in lib.listSync(recursive: true))
        if (entity is File && _isHandWritten(path: entity.path, lib: lib.path)) entity.path,
    ]..sort();
    for (final path in paths) {
      final inputs = inputsOf(File(path).readAsStringSync());
      if (inputs.isNotEmpty) files[p.relative(path, from: lib.path)] = inputs;
    }
    return BuildInputs._(files);
  }

  /// The `part` directives and the `@Job` and `@Event` annotations of
  /// [content], then its groups of log messages and of analytics events,
  /// each from its `@Log(` or `@Analytics(` to the `}` that closes its class
  /// at the start of a line.
  static String inputsOf(String content) {
    final inputs = <String>[];
    var isInGroup = false;
    for (final line in content.split('\n')) {
      if (line.startsWith('part ') || line.startsWith('@Job(name: ') || line.startsWith('@Event(')) {
        inputs.add(line.trim());
      }
      if (line.startsWith('@Log(') || line.startsWith('@Analytics(')) isInGroup = true;
      if (isInGroup) inputs.add(line.trimRight());
      if (isInGroup && line.startsWith('}')) isInGroup = false;
    }
    return inputs.join('\n');
  }

  /// The files that the `part` directives of [lib] name and that do not
  /// exist yet, which only the build writes, relative to [lib].
  static List<String> missingPartsOf(Directory lib) {
    final missing = <String>[];
    if (!lib.existsSync()) return missing;
    final pattern = RegExp(r'''^part\s+['"]([^'"]+)['"]\s*;''', multiLine: true);
    for (final entity in lib.listSync(recursive: true)) {
      if (entity is! File || !_isHandWritten(path: entity.path, lib: lib.path)) continue;
      for (final match in pattern.allMatches(entity.readAsStringSync())) {
        final part = p.normalize(p.join(p.dirname(entity.path), match.group(1)));
        if (!File(part).existsSync()) missing.add(p.relative(part, from: lib.path));
      }
    }
    return missing..sort();
  }

  static bool _isHandWritten({required String path, required String lib}) {
    if (!path.endsWith('.dart') || path.endsWith('.g.dart')) return false;
    return p.split(p.relative(path, from: lib)).first != 'gen';
  }

  /// Whether [other] holds the same `part` directives and groups of log
  /// messages, file by file.
  bool isSameAs(BuildInputs other) =>
      other.files.length == files.length && files.entries.every((entry) => other.files[entry.key] == entry.value);
}
