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
import 'package:path/path.dart' as p;

/// Brings the preferences of a services package to the shape of
/// fiber_services 5, as `dart run fiber_services:fix` does before its quick
/// fixes: `PreferenceBoolean(key: 'k', isOnByDefault: true)` becomes
/// `PreferenceBoolean(key: 'k', defaultValue: true)`, as every other
/// preference names its default value.
///
/// ```dart
/// PreferenceMigration(Directory.current).run();
/// ```
final class PreferenceMigration {
  /// The root of the services package.
  final Directory directory;

  /// The migration of the package in [directory].
  const PreferenceMigration(this.directory);

  /// Migrates the hand-written files of `lib/`, `test/` and `example/`,
  /// and answers whether a file changed.
  bool run() {
    var isChanged = false;
    for (final folder in ['lib', 'test', 'example']) {
      final root = Directory(p.join(directory.path, folder));
      if (!root.existsSync()) continue;
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart') || entity.path.endsWith('.g.dart')) continue;
        final before = entity.readAsStringSync();
        final after = migrate(before);
        if (after != before) {
          entity.writeAsStringSync(after);
          isChanged = true;
        }
      }
    }
    return isChanged;
  }

  /// [source] with each `isOnByDefault:` of a `PreferenceBoolean` named
  /// `defaultValue:`.
  static String migrate(String source) {
    if (!source.contains('isOnByDefault')) return source;
    final finder = _Finder();
    parseString(content: source, throwIfDiagnostics: false).unit.accept(finder);
    var result = source;
    for (final offset in finder.offsets.reversed) {
      result = result.replaceRange(offset, offset + 'isOnByDefault'.length, 'defaultValue');
    }
    return result;
  }
}

/// The offsets of the `isOnByDefault` labels of the `PreferenceBoolean`
/// built in a file, in their order.
final class _Finder extends RecursiveAstVisitor<void> {
  final List<int> offsets = [];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'PreferenceBoolean') _add(node.argumentList);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'PreferenceBoolean') _add(node.argumentList);
    super.visitInstanceCreationExpression(node);
  }

  void _add(ArgumentList arguments) {
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == 'isOnByDefault') offsets.add(argument.name.offset);
    }
  }
}
