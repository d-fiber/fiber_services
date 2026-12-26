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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/initializer_declaration_error.dart';
import 'package:source_gen/source_gen.dart';

/// Reads the `@Initialize` functions of `lib/init.dart`, which the
/// generated `Services._create()` calls before it creates any service, and
/// stops the build on an `@Initialize` anywhere else.
final class InitializerReader {
  /// Finds `@Initialize()`, by name so that the builder does not load the
  /// package it reads.
  static const TypeChecker _initialize = TypeChecker.typeNamedLiterally('Initialize', inPackage: 'fiber_services');

  /// `Initialize(`, also behind an import prefix.
  static final RegExp _mayDeclare = RegExp(r'\bInitialize\s*\(');

  /// The file of the functions, relative to the package: `lib/init.dart`.
  final String initFile;

  /// A reader of the functions of [initFile].
  const InitializerReader(this.initFile);

  /// Whether [source] may hold an `@Initialize()`, read as text before the
  /// analyzer resolves the library.
  static bool mayDeclareInitializer(String source) => _mayDeclare.hasMatch(source);

  /// The `@Initialize` functions of [library], whose file is at [path],
  /// relative to the package, in the order of the file; empty when [path]
  /// is not [initFile].
  ///
  /// Throws a [MisplacedInitializerError] on an `@Initialize` outside of
  /// [initFile] or on something else than a top-level function, and an
  /// [InvalidInitializerSignatureError] on a function the generated code
  /// cannot call.
  List<InitializerSpec> initializersOf({required LibraryElement library, required String path}) {
    final isInitFile = path == initFile;
    final initializers = <InitializerSpec>[];
    for (final element in _annotated(library)) {
      if (isInitFile && element is TopLevelFunctionElement) {
        initializers.add(_specOf(element));
      } else {
        throw MisplacedInitializerError(element: element, path: path, initFile: initFile);
      }
    }
    return initializers;
  }

  /// Every declaration of [library] annotated with `@Initialize`, at the top
  /// level or in a type, the top-level functions in the order of the file.
  static List<Element> _annotated(LibraryElement library) {
    final functions = [...library.topLevelFunctions]
      ..sort((first, second) => first.firstFragment.offset.compareTo(second.firstFragment.offset));
    final elements = <Element>[
      ...functions,
      for (final element in library.children)
        if (element is! TopLevelFunctionElement) ...[element, ...element.children],
    ];
    return [
      for (final element in elements)
        if (_isAnnotated(element)) element,
    ];
  }

  /// Whether [element] carries `@Initialize`.
  static bool _isAnnotated(Element element) => _initialize.hasAnnotationOf(element, throwOnUnresolved: false);

  /// What the second pass needs to call [element].
  ///
  /// Throws an [InvalidInitializerSignatureError] when the function is
  /// private, generic, has a parameter, is a generator, or returns anything
  /// else than `void` from a synchronous body or `Future<void>`.
  static InitializerSpec _specOf(TopLevelFunctionElement element) {
    final reason = _refusalOf(element);
    if (reason != null) {
      throw InvalidInitializerSignatureError(element: element, reason: reason);
    }
    return InitializerSpec(
      name: element.displayName,
      libraryUri: '${element.library.uri}',
      isAsync: element.returnType is! VoidType,
    );
  }

  /// Why the generated code cannot call [element], `null` when it can.
  static String? _refusalOf(TopLevelFunctionElement element) {
    final fragment = element.firstFragment;
    final returnType = element.returnType;
    if (element.isPrivate) return 'is private, so the generated file cannot call it';
    if (element.typeParameters.isNotEmpty) return 'has type parameters, which the generated code cannot choose';
    if (element.formalParameters.isNotEmpty) return 'has parameters, which the generated code has no value for';
    if (fragment.isGenerator) return 'is a generator: return void or Future<void>';
    if (returnType is VoidType) {
      return fragment.isAsynchronous
          ? 'returns void from an async body, which cannot be awaited: return Future<void>'
          : null;
    }
    if (returnType is InterfaceType &&
        returnType.isDartAsyncFuture &&
        returnType.nullabilitySuffix == NullabilitySuffix.none &&
        returnType.typeArguments.single is VoidType) {
      return null;
    }
    return 'returns ${returnType.getDisplayString()}: return void or Future<void>';
  }
}
