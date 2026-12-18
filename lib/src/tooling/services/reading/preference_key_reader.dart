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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services/src/tooling/services/models/preference_key_spec.dart';
import 'package:source_gen/source_gen.dart';

/// Reads the key of each preference a library declares, at the top level
/// or as a field of a class, in the library or in its parts, so that the
/// second pass of the builder stops the build when two preferences of the
/// package share a key: they would read and overwrite each other's value.
///
/// A key is a string literal in snake_case, such as
/// `PreferenceBoolean(key: 'is_onboarding_done')`, with an optional
/// `init.` prefix for the preferences of `lib/init.dart`.
final class PreferenceKeyReader {
  /// Finds the type of a preference, by name so that the builder does not
  /// load the package it reads.
  static const TypeChecker _preference = TypeChecker.typeNamedLiterally('Preference', inPackage: 'fiber_services');

  /// `Preference...(`, also behind an import prefix.
  static final RegExp _mayDeclare = RegExp(r'\bPreference\w*\s*(<[^(]*>)?\s*\(');

  /// The form of a key: snake_case, with an optional `init.` prefix.
  static final RegExp _keyForm = RegExp(r'^(init\.)?[a-z][a-z0-9]*(_[a-z0-9]+)*$');

  const PreferenceKeyReader._();

  /// Whether [source] may declare a preference, read as text before the
  /// analyzer resolves the library.
  static bool mayDeclarePreference(String source) => _mayDeclare.hasMatch(source);

  /// The preferences [unit] declares, the file at [path] of [library],
  /// relative to the package, with their keys.
  ///
  /// Throws a [PreferenceKeyNotLiteralError] when a key is not a string
  /// literal, and a [PreferenceKeyFormError] when it is not in snake_case.
  static List<PreferenceKeySpec> keysOf({
    required LibraryElement library,
    required CompilationUnit unit,
    required String path,
  }) {
    final keys = <PreferenceKeySpec>[];
    for (final declaration in unit.declarations) {
      switch (declaration) {
        case TopLevelVariableDeclaration(:final variables):
          for (final variable in variables.variables) {
            final element = library.getTopLevelVariable(variable.name.lexeme);
            keys.addAll(_keyOf(variable: variable, element: element, unit: unit, path: path));
          }
        case ClassDeclaration():
          final type = library.getClass(declaration.namePart.typeName.lexeme);
          for (final member in declaration.body.members) {
            if (member is FieldDeclaration) {
              for (final variable in member.fields.variables) {
                final element = type?.getField(variable.name.lexeme);
                keys.addAll(_keyOf(variable: variable, element: element, unit: unit, path: path));
              }
            }
          }
        default:
          break;
      }
    }
    return keys;
  }

  /// The key of [variable], declared in [unit] at [path], when [element]
  /// is a preference.
  static List<PreferenceKeySpec> _keyOf({
    required VariableDeclaration variable,
    required VariableElement? element,
    required CompilationUnit unit,
    required String path,
  }) {
    final type = element?.type;
    if (element == null || type == null || !_preference.isAssignableFromType(type)) return const [];
    final arguments = switch (variable.initializer) {
      InstanceCreationExpression(:final argumentList) => argumentList,
      MethodInvocation(:final argumentList) => argumentList,
      _ => null,
    };
    for (final argument in arguments?.arguments ?? const <Argument>[]) {
      if (argument case NamedArgument(name: Token(lexeme: 'key'), argumentExpression: final expression)) {
        final key = switch (expression) {
          SimpleStringLiteral(:final value) => value,
          _ => throw PreferenceKeyNotLiteralError(element),
        };
        if (!_keyForm.hasMatch(key)) {
          throw PreferenceKeyFormError(element: element, key: key);
        }
        final line = unit.lineInfo.getLocation(variable.offset).lineNumber;
        return [PreferenceKeySpec(key: key, name: variable.name.lexeme, place: '$path:$line')];
      }
    }
    return const [];
  }
}

/// The key of a preference is not a string literal, so the build cannot
/// read it.
final class PreferenceKeyNotLiteralError extends InvalidGenerationSourceError {
  /// The error of the preference [element].
  PreferenceKeyNotLiteralError(Element element)
    : super(
        "The key of a preference is a string literal, so the build reads it: write key: '<snake_case>'.",
        element: element,
      );
}

/// The key of a preference is not in snake_case.
final class PreferenceKeyFormError extends InvalidGenerationSourceError {
  /// The error of the preference [element], kept under [key].
  PreferenceKeyFormError({required Element element, required String key})
    : super(
        "'$key' is not a preference key: write '${snakeCaseOf(key)}' (snake_case, with an optional 'init.' "
        'prefix).',
        element: element,
      );

  /// [key] in snake_case: `autoSync` and `sync count` give `auto_sync` and
  /// `sync_count`; an `init.` prefix is kept.
  static String snakeCaseOf(String key) {
    final prefix = key.startsWith('init.') ? 'init.' : '';
    final words = key
        .substring(prefix.length)
        .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (match) => '${match[1]}_${match[2]}')
        .toLowerCase()
        .split(RegExp('[^a-z0-9]+'))
        .where((word) => word.isNotEmpty);
    return '$prefix${words.join('_')}';
  }
}
