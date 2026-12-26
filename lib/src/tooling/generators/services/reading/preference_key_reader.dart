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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/services/models/preference_key_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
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
  static bool isPreferencePossible(String source) => _mayDeclare.hasMatch(source);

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
      final expression = switch (argument) {
        NamedArgument(name: Token(lexeme: 'key'), argumentExpression: final expression) => expression,
        NamedArgument() => null,
        _ => argument.argumentExpression,
      };
      if (expression != null) {
        final key = switch (expression) {
          SimpleStringLiteral(:final value) => value,
          _ => throw PreferenceKeyNotLiteralError(element),
        };
        if (!_keyForm.hasMatch(key)) {
          throw PreferenceKeyFormError(element: element, key: key);
        }
        final line = unit.lineInfo.getLocation(variable.offset).lineNumber;
        return [
          PreferenceKeySpec(
            key: key,
            name: variable.name.lexeme,
            place: '$path:$line',
            model: _modelOf(type: type, element: element),
          ),
        ];
      }
    }
    return const [];
  }
}

/// The model [type] keeps when it is a `PreferenceObject` or a
/// `PreferenceObjectOrNull`, declared by [element], `null` for any other
/// preference.
///
/// Throws a [PreferenceModelError] when the model has no
/// `fromJson(Object? json)` or no `toJson()`.
TypeReference? _modelOf({required DartType type, required VariableElement element}) {
  if (type is! InterfaceType || !_objectPreferences.contains(type.element.name)) return null;
  if (type.element.library.uri.toString() != _objectPreferenceLibraries[type.element.name]) return null;
  final model = type.typeArguments.firstOrNull;
  if (model is! InterfaceType || model.element is! ClassElement) {
    throw PreferenceModelError(element: element, model: model?.getDisplayString() ?? 'Object');
  }
  final modelClass = model.element as ClassElement;
  final name = modelClass.name ?? '';
  if (name.startsWith('_') || !_hasFromJson(modelClass) || !_hasToJson(modelClass)) {
    throw PreferenceModelError(element: element, model: name);
  }
  return TypeReference(name: name, libraryUri: '${modelClass.library.uri}');
}

/// The object preferences, by name, and the library each one is declared
/// in.
const Map<String, String> _objectPreferenceLibraries = {
  'PreferenceObject': 'package:fiber_services/src/preferences/preference/object/preference_object.dart',
  'PreferenceObjectOrNull': 'package:fiber_services/src/preferences/preference/object/preference_object_or_null.dart',
};

final Set<String> _objectPreferences = _objectPreferenceLibraries.keys.toSet();

/// Whether [model] has a `fromJson` constructor or static method that takes
/// one JSON value, `Object?` or `Object`, and nothing else required.
bool _hasFromJson(ClassElement model) {
  final constructor = model.constructors.where((constructor) => constructor.name == 'fromJson').firstOrNull;
  final method = model.methods.where((method) => method.isStatic && method.name == 'fromJson').firstOrNull;
  final parameters = constructor?.formalParameters ?? method?.formalParameters;
  if (parameters == null || parameters.isEmpty) return false;
  final first = parameters.first;
  final isJson = first.isPositional && (first.type.isDartCoreObject || first.type is DynamicType);
  final isRestOptional = parameters.skip(1).every((parameter) => !parameter.isRequired);
  final isReturningModel = method == null || method.returnType.element == model;
  return isJson && isRestOptional && isReturningModel;
}

/// Whether [model] has an instance `toJson()` that needs no argument.
bool _hasToJson(ClassElement model) {
  final toJson = model.lookUpMethod(name: 'toJson', library: model.library);
  return toJson != null && !toJson.isStatic && toJson.formalParameters.every((parameter) => !parameter.isRequired);
}

/// The model of a `PreferenceObject` or a `PreferenceObjectOrNull` does not
/// write its own JSON, so the build cannot register it.
final class PreferenceModelError extends InvalidGenerationSourceError {
  /// The error of the preference [element], which keeps a [model].
  PreferenceModelError({required Element element, required String model})
    : super(
        "'$model' keeps no JSON of its own: a PreferenceObject keeps a public model with a fromJson(Object? json) "
        'and a toJson(). Write it with fiber_json:\n'
        '\n'
        '@Json()\n'
        'final class $model {\n'
        '  factory $model.fromJson(Object? json) => _\$${model}FromJson(json);\n'
        '\n'
        '  Map<String, Object?> toJson() => _\$${model}ToJson(this);\n'
        '}',
        element: element,
      );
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
