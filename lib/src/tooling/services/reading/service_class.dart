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
import 'package:fiber_services/src/tooling/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/services/reading/service_declaration_error.dart';
import 'package:source_gen/source_gen.dart';

/// A class annotated with `@Service`, read for what the generated code
/// needs: how to create it, what it needs, and the type it is read as.
final class ServiceClass {
  /// Finds `ServiceImpl`, which every service extends or implements, by
  /// name so that the builder does not load the package it reads.
  static const TypeChecker _serviceImpl = TypeChecker.typeNamedLiterally(
    'ServiceImpl',
    inPackage: 'fiber_services',
  );

  /// The class, as the analyzer resolved it.
  final ClassElement element;

  /// Whether this class overrides `ServiceImpl.init()`, which
  /// `Services.initialize()` then awaits.
  late final bool hasInit = _overrides('init');

  /// Whether this class overrides `ServiceImpl.dispose()`, which
  /// `Services.dispose()` then calls.
  late final bool hasDispose = _overrides('dispose');

  /// The class [element].
  ServiceClass(this.element);

  /// The name of the class.
  String get name => element.name ?? '';

  /// The type this service is read as: its abstract superclass, else its
  /// only interface, else the class itself; never `ServiceImpl`.
  InterfaceType get registeredType {
    if (element.supertype
        case InterfaceType(element: ClassElement(isAbstract: true)) &&
            final superclass
        when !_serviceImpl.isExactlyType(superclass)) {
      return superclass;
    }
    final interfaces = [
      for (final interface in element.interfaces)
        if (!_serviceImpl.isExactlyType(interface)) interface,
    ];
    if (interfaces case [final interface]) return interface;
    return element.thisType;
  }

  /// The parameters of the public unnamed constructor, which creates the
  /// service, in order: what the service needs.
  ///
  /// Throws a [CreateMethodError] when the class declares a `create()`,
  /// which the builder does not call, and a [MissingConstructorError] when
  /// it has no public unnamed constructor.
  List<DependencySpec> get dependencies => [
    for (final parameter in _constructor.formalParameters)
      _dependencyOf(parameter),
  ];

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
      throw UnbuildableServiceError(
        element: element,
        className: name,
        reason: reason,
      );
    }
  }

  /// Throws a [NotAServiceImplError] when this class neither extends nor
  /// implements `ServiceImpl`, with the declaration to write.
  void checkServiceImpl() {
    if (_serviceImpl.isAssignableFrom(element)) return;
    final superclass = element.supertype;
    final implemented = [
      if (superclass != null && !superclass.isDartCoreObject) superclass,
      ...element.interfaces,
    ].map((type) => type.getDisplayString());
    final mixins = element.mixins.map((type) => type.getDisplayString());
    throw NotAServiceImplError(
      element: element,
      declaration: [
        'final class ${element.name} extends ServiceImpl',
        if (mixins.isNotEmpty) 'with ${mixins.join(', ')}',
        if (implemented.isNotEmpty) 'implements ${implemented.join(', ')}',
      ].join(' '),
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
      typeName: isNullable && display.endsWith('?')
          ? display.substring(0, display.length - 1)
          : display,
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
