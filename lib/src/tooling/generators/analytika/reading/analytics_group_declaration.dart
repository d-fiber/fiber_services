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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';

/// A group declared in another file of the package, read from its source,
/// to refuse two groups with one getter or one tag, and two events with one
/// name.
final class AnalyticsGroupDeclaration {
  /// The name of the class.
  final String className;

  /// The tag of the group.
  final String tag;

  /// The getter of the group on `analytika`.
  final String getter;

  /// The names its events are recorded with.
  final List<String> eventNames;

  /// The file, relative to the root of the package.
  final String path;

  /// The group [className] of [path], with [tag], reached by [getter],
  /// whose events are [eventNames].
  const AnalyticsGroupDeclaration({
    required this.className,
    required this.tag,
    required this.getter,
    required this.eventNames,
    required this.path,
  });

  /// The groups of [source], the file [path], whose tag and name are
  /// literals. A file that does not parse gives what it can.
  static List<AnalyticsGroupDeclaration> readAll({required String source, required String path}) {
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    return [
      for (final declaration in unit.declarations)
        if (declaration is ClassDeclaration)
          for (final annotation in declaration.metadata)
            if (_isNamed(annotation: annotation, name: 'Analytics'))
              ?_declarationOf(declaration: declaration, annotation: annotation, path: path),
    ];
  }

  static bool _isNamed({required Annotation annotation, required String name}) => switch (annotation.name) {
    PrefixedIdentifier(:final identifier) => identifier.name == name,
    final Identifier identifier => identifier.name == name,
  };

  static AnalyticsGroupDeclaration? _declarationOf({
    required ClassDeclaration declaration,
    required Annotation annotation,
    required String path,
  }) {
    String? tag;
    String? name;
    var isNamed = false;
    for (final argument in [...?annotation.arguments?.arguments]) {
      if (argument is! NamedArgument) continue;
      final expression = argument.argumentExpression;
      final value = expression is StringLiteral ? expression.stringValue : null;
      switch (argument.name.lexeme) {
        case 'tag':
          tag = value;
        case 'name':
          name = value;
          isNamed = true;
      }
    }
    if (tag == null || (isNamed && name == null)) return null;
    final groupTag = tag;
    return AnalyticsGroupDeclaration(
      className: declaration.namePart.typeName.lexeme,
      tag: groupTag,
      getter: camelCase(name ?? groupTag),
      eventNames: [
        for (final member in declaration.body.members)
          if (member is MethodDeclaration && member.metadata.any((meta) => _isNamed(annotation: meta, name: 'Track')))
            '${groupTag}_${snakeCaseOf(member.name.lexeme)}',
      ],
      path: path,
    );
  }
}
