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
import 'package:fiber_services/src/tooling/generators/services/reading/service_class.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_declaration_error.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';
import 'package:source_gen/source_gen.dart';

/// What the `@Service(...)` of a class sets: `name`, `lazy`, `internal`,
/// `order` and `traced`.
final class ServiceOptions {
  /// The name of the service in snake_case, whose lowerCamelCase form is
  /// its getter, `null` to take it from the type.
  final String? name;

  /// Whether the service is created on its first read.
  final bool isLazy;

  /// Whether the service has no getter in `Services`.
  final bool isInternal;

  /// The place of the service among those that do not need each other,
  /// `null` when the annotation sets none.
  final int? order;

  /// Whether `Chrono` times the calls of the service.
  final bool isTraced;

  /// The options written in [annotation].
  ServiceOptions(ConstantReader annotation)
    : name = annotation.peek('name')?.stringValue,
      isLazy = annotation.read('isLazy').boolValue,
      isInternal = annotation.read('isInternal').boolValue,
      order = annotation.peek('order')?.intValue,
      isTraced = annotation.peek('isTraced')?.boolValue ?? true;

  /// The names `@Service(name:)` accepts: lowercase letters and digits, in
  /// words joined by one underscore, starting with a letter.
  static final RegExp nameFormat = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  /// The name of the getter of the service of [element], read as
  /// [typeName]: [name], else [typeName] without its type arguments nor its
  /// `Service` suffix, in lowerCamelCase.
  ///
  /// Throws an [InvalidServiceNameError] when [name] is not in snake_case,
  /// and an [InvalidGetterNameError] when the getter is not a name of Dart.
  String getterName({required String typeName, required Element element}) {
    final written = name;
    if (written != null && !nameFormat.hasMatch(written)) {
      throw InvalidServiceNameError(element: element, name: written);
    }
    final getter = camelCase(written ?? _withoutServiceSuffix(typeName));
    if (!isIdentifier(getter)) {
      throw InvalidGetterNameError(element: element, name: getter);
    }
    return getter;
  }

  /// Throws a [ServiceDeclarationError] when these options contradict
  /// [service]: an internal service with a [name], or a lazy service with
  /// an `initialize()` to await or with an [order].
  void check(ServiceClass service) {
    final element = service.element;
    if (name case final name? when isInternal) {
      throw NamedInternalServiceError(element: element, name: name);
    }
    if (isLazy && service.isInitializeDeclared) {
      throw LazyServiceInitError(element);
    }
    if (order case final order? when isLazy) {
      throw LazyServiceOrderError(element: element, order: order);
    }
  }

  /// [typeName] without its type arguments, then without its `Service`
  /// suffix unless it is all of the name: `NetworkService<T>` gives
  /// `Network`.
  static String _withoutServiceSuffix(String typeName) {
    const suffix = 'Service';
    final base = typeName.replaceAll(RegExp('<.*'), '');
    return base.endsWith(suffix) && base != suffix ? base.substring(0, base.length - suffix.length) : base;
  }
}
