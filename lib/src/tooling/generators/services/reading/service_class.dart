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
import 'package:fiber_services/src/tooling/generators/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_declaration_error.dart';
import 'package:source_gen/source_gen.dart';

/// A class annotated with `@Service`, read for what the generated code
/// needs: how to create it, what it needs, and the type it is read as.
final class ServiceClass {
  /// Finds `ServiceImpl`, which every service extends, by name so that the
  /// builder does not load the package it reads.
  static const TypeChecker _serviceImpl = TypeChecker.typeNamedLiterally('ServiceImpl', inPackage: 'fiber_services');

  /// The class, as the analyzer resolved it.
  final ClassElement element;

  /// Whether this class overrides `ServiceImpl.initialize()`, which
  /// `Services.initialize()` then awaits.
  late final bool isInitializeDeclared = _overrides('initialize');

  /// The class [element].
  ServiceClass(this.element);

  /// The name of the class.
  String get name => element.name ?? '';

  /// The type this service is read as: its contract, the one interface it
  /// implements.
  ///
  /// Throws a [MissingContractError] when it implements none, a
  /// [SeveralContractsError] when it implements more than one, and a
  /// [ContractShapeError] when its contract is not an
  /// `abstract interface class`.
  InterfaceType get registeredType {
    final contracts = element.interfaces;
    switch (contracts) {
      case []:
        throw MissingContractError(element: element, contract: _contractName);
      case [final contract]:
        if (contract.element case ClassElement(isInterface: true, isAbstract: true)) return contract;
        throw ContractShapeError(element: element, contract: contract.getDisplayString());
      default:
        throw SeveralContractsError(
          element: element,
          contracts: contracts.map((contract) => contract.getDisplayString()).toList(),
        );
    }
  }

  /// The parameters of the public unnamed constructor, which creates the
  /// service, in order: the services it needs.
  ///
  /// Throws a [CreateMethodError] when the class declares a `create()`,
  /// which the builder does not call, a [MissingConstructorError] when it
  /// has no public unnamed constructor, and a [ServiceParameterError] when
  /// a parameter is not a required `this._name`.
  List<DependencySpec> get dependencies =>
      _constructor.formalParameters.map((parameter) => _dependencyOf(_checked(parameter))).toList();

  /// Throws an [UnbuildableServiceError] when this class is private,
  /// abstract or generic, so that the generated code cannot create it, or
  /// cannot name its type.
  void checkBuildable() {
    final reason = name.startsWith('_')
        ? UnbuildableReason.private
        : element.isAbstract
        ? UnbuildableReason.abstract
        : element.typeParameters.isNotEmpty
        ? UnbuildableReason.generic
        : null;
    if (reason != null) {
      throw UnbuildableServiceError(element: element, className: name, reason: reason);
    }
  }

  /// Throws a [NotAServiceImplError] when this class does not extend
  /// `ServiceImpl` itself, with the declaration to write.
  void checkServiceImpl() {
    final superclass = element.supertype;
    if (superclass != null && _serviceImpl.isExactlyType(superclass)) return;
    final implemented = [
      if (superclass != null && !superclass.isDartCoreObject) superclass,
      ...element.interfaces,
    ].map((type) => type.getDisplayString());
    final contracts = implemented.isEmpty ? [_contractName] : implemented;
    final mixins = element.mixins.map((type) => type.getDisplayString());
    throw NotAServiceImplError(
      element: element,
      declaration: [
        'final class ${element.name} extends ServiceImpl',
        if (mixins.isNotEmpty) 'with ${mixins.join(', ')}',
        'implements ${contracts.join(', ')}',
      ].join(' '),
    );
  }

  /// The name of the contract a class without one would implement: its
  /// name without `Impl`.
  String get _contractName => name.endsWith('Impl') ? name.substring(0, name.length - 'Impl'.length) : name;

  /// [parameter], once checked to be a required `this._name`.
  ///
  /// Throws a [ServiceParameterError] otherwise.
  FormalParameterElement _checked(FormalParameterElement parameter) {
    final field = switch (parameter) {
      FieldFormalParameterElement(:final field?) => field,
      _ => null,
    };
    final fieldName = field?.name ?? '';
    if (parameter.isRequired && fieldName.startsWith('_') && !parameter.hasDefaultValue) return parameter;
    final declared = parameter.name ?? '';
    throw ServiceParameterError(
      element: element,
      parameter: '${parameter.type.getDisplayString()} $declared',
      name: declared.startsWith('_') ? declared.substring(1) : declared,
    );
  }

  /// Whether this class overrides the method [name] of `ServiceImpl`,
  /// itself, through a superclass or through a mixin such as
  /// `ChangeNotifier`.
  bool _overrides(String name) {
    final method = element.thisType.lookUpMethod(name, element.library);
    final owner = method?.enclosingElement;
    return owner != null && !_serviceImpl.isExactly(owner);
  }

  /// The public unnamed constructor.
  ///
  /// Throws a [CreateMethodError] or a [MissingConstructorError], as
  /// [dependencies] says.
  ConstructorElement get _constructor {
    if (element.getMethod('create') case final create?) {
      throw CreateMethodError(create: create, className: element.name);
    }
    final constructor = element.unnamedConstructor;
    if (constructor == null || constructor.isPrivate) {
      throw MissingConstructorError(element);
    }
    return constructor;
  }

  /// What the second pass needs to know of [parameter] to give it a
  /// service.
  static DependencySpec _dependencyOf(FormalParameterElement parameter) {
    final type = parameter.type;
    final isNullable = type.nullabilitySuffix == NullabilitySuffix.question;
    final display = type.getDisplayString();
    return DependencySpec(
      name: parameter.name ?? '',
      typeName: isNullable && display.endsWith('?') ? display.substring(0, display.length - 1) : display,
      typeLibraryUri: switch (type) {
        InterfaceType(:final element) => '${element.library.uri}',
        _ => '',
      },
      isNamed: parameter.isNamed,
      isRequired: parameter.isRequired,
      isNullable: isNullable,
    );
  }
}
