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
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';
import 'package:source_gen/source_gen.dart';

/// A `@Service` class that the builder cannot create as written, which
/// stops the build with a message that says what to change, pointing at
/// the class.
sealed class ServiceDeclarationError extends InvalidGenerationSourceError {
  /// The error of [element] that stops the build with [message].
  ServiceDeclarationError({required String message, required Element element}) : super(message, element: element);
}

/// Why the generated code cannot create a class, or cannot name its type.
enum UnbuildableReason {
  /// Its name starts with `_`, so the generated file cannot read it.
  private('private'),

  /// It is abstract, so it has no instance of its own.
  abstract('abstract'),

  /// It has type parameters, which the builder cannot choose.
  generic('generic, so the generated code cannot choose its type arguments');

  /// The end of the sentence `ClockService is ...` in the message.
  final String description;

  const UnbuildableReason(this.description);
}

/// The class is private, abstract or generic.
final class UnbuildableServiceError extends ServiceDeclarationError {
  /// The error of the class [element], named [className], for [reason].
  UnbuildableServiceError({required ClassElement element, required String className, required UnbuildableReason reason})
    : super(
        message:
            '@Service goes on a public class that can be built: $className is '
            '${reason.description}.',
        element: element,
      );
}

/// The class does not extend `ServiceImpl` directly.
final class NotAServiceImplError extends ServiceDeclarationError {
  /// The error of the class [element], whose message shows [declaration],
  /// the line to write in its place.
  NotAServiceImplError({required ClassElement element, required String declaration})
    : super(message: "'${element.name}' is a service: write '$declaration'.", element: element);
}

/// The class implements no contract, the interface it is read through.
final class MissingContractError extends ServiceDeclarationError {
  /// The error of the class [element], whose contract would be named
  /// [contract].
  MissingContractError({required ClassElement element, required String contract})
    : super(
        message:
            "'${element.name}' implements no contract: declare 'abstract interface class $contract {}' "
            "and write 'final class ${element.name} extends ServiceImpl implements $contract'.",
        element: element,
      );
}

/// The class implements more than its contract.
final class SeveralContractsError extends ServiceDeclarationError {
  /// The error of the class [element], which implements [contracts], the
  /// first being the one it keeps.
  SeveralContractsError({required ClassElement element, required List<String> contracts})
    : super(
        message:
            "'${element.name}' implements ${_list(contracts)}: a service implements its contract only; "
            'move the members of ${_list(contracts.sublist(1))} into ${contracts.first}.',
        element: element,
      );

  /// [names] as `A`, `A and B`, or `A, B and C`.
  static String _list(List<String> names) =>
      names.length < 2 ? names.join() : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}

/// The contract of the class is not an `abstract interface class`.
final class ContractShapeError extends ServiceDeclarationError {
  /// The error of the class [element], whose contract is [contract].
  ContractShapeError({required ClassElement element, required String contract})
    : super(
        message:
            "'$contract' is the contract of '${element.name}': declare it 'abstract interface class $contract', "
            'with no member body.',
        element: element,
      );
}

/// A parameter of the constructor is not a service received as a required
/// `this._name`.
final class ServiceParameterError extends ServiceDeclarationError {
  /// The error of the class [element], whose constructor declares
  /// [parameter], written as in its source.
  ServiceParameterError({required ClassElement element, required String parameter, required String name})
    : super(
        message:
            "'${element.name}($parameter)': a service receives only the services it needs, as 'this._$name', "
            'required; move other values into a private constant of its file.',
        element: element,
      );
}

/// The `name` of the annotation is not written in snake_case.
final class InvalidServiceNameError extends ServiceDeclarationError {
  /// The error of the class [element], whose `@Service` gives [name].
  InvalidServiceNameError({required Element element, required String name})
    : super(
        message:
            '@Service(name: "$name") must be written in snake_case, in lowercase letters, digits and _, starting '
            'with a letter, such as "${snakeCaseOf(name)}": its lowerCamelCase form becomes the getter. Run '
            'dart run fiber_services:fix to rewrite it; the getter stays the same.',
        element: element,
      );
}

/// The getter of a service is not a name of Dart, such as a reserved word.
final class InvalidGetterNameError extends ServiceDeclarationError {
  /// The error of the class [element], whose getter would be [name].
  InvalidGetterNameError({required Element element, required String name})
    : super(
        message:
            'The getter Services.....$name of ${element.name} is not a name of Dart: give @Service a name in '
            'snake_case that gives another one.',
        element: element,
      );
}

/// The class declares a `create()`, which the builder does not call.
final class CreateMethodError extends ServiceDeclarationError {
  /// The error of the method [create] of the class [className].
  CreateMethodError({required MethodElement create, required String? className})
    : super(
        message:
            '$className declares create(), which the builder does not call: '
            'create the service with a public constructor, and read what it '
            'needs to await in initialize(), which Services.initialize() awaits '
            'before any other service reads it:\n'
            '  late final SharedPreferences _prefs;\n'
            '  @override\n'
            '  Future<void> initialize() async => '
            '_prefs = await SharedPreferences.getInstance();',
        element: create,
      );
}

/// The class has no public unnamed constructor to create it with.
final class MissingConstructorError extends ServiceDeclarationError {
  /// The error of the class [element].
  MissingConstructorError(ClassElement element)
    : super(
        message:
            '${element.name} needs a public unnamed constructor: the builder '
            'creates the service with it.',
        element: element,
      );
}

/// An internal service has a `name`, while it has no getter to name.
final class NamedInternalServiceError extends ServiceDeclarationError {
  /// The error of the class [element], named [name] by its annotation.
  NamedInternalServiceError({required ClassElement element, required String name})
    : super(
        message:
            '${element.name} is internal, so it has no getter in Services and '
            'name: "$name" has nothing to name: remove name.',
        element: element,
      );
}

/// A lazy service overrides `initialize()`, which its getter cannot await.
final class LazyServiceInitError extends ServiceDeclarationError {
  /// The error of the class [element].
  LazyServiceInitError(ClassElement element)
    : super(
        message:
            '${element.name} is lazy, so it is created when its getter is read, '
            'which cannot await its initialize(): move that work elsewhere, or remove '
            'lazy.',
        element: element,
      );
}

/// A lazy service has an `order`, while `Services.initialize()` does not
/// create it.
final class LazyServiceOrderError extends ServiceDeclarationError {
  /// The error of the class [element], given [order].
  LazyServiceOrderError({required ClassElement element, required int order})
    : super(
        message:
            '${element.name} is lazy, so Services.initialize() does not create it '
            'and order: $order has nothing to place: remove order.',
        element: element,
      );
}

/// The file of the service is outside the root of the facades.
final class ServiceOutsideRootError extends ServiceDeclarationError {
  /// The error of the class [element], whose file is in [folder], outside
  /// of [root].
  ServiceOutsideRootError({required ClassElement element, required String folder, required String root})
    : super(
        message:
            'This service is in $folder, outside of the root of the facades '
            '($root, the "root" option of fiber_services|services in '
            'build.yaml).',
        element: element,
      );
}

/// A traced service declares a default value its contract does not, which
/// the traced class, written from the contract, would replace.
final class TracedDefaultMismatchError extends ServiceDeclarationError {
  /// The error of the class [element], whose [method] gives [parameter] the
  /// default [serviceDefault] while its contract gives [contractDefault].
  TracedDefaultMismatchError({
    required ClassElement element,
    required String method,
    required String parameter,
    required String? serviceDefault,
    required String? contractDefault,
  }) : super(
         message:
             '${element.name}.$method gives $parameter the default ${serviceDefault ?? 'none'}, its contract '
             '${contractDefault ?? 'none'}: Chrono times the service through its contract, so give both the same '
             'default, or write @Service(isTraced: false).',
         element: element,
       );
}
