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
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

/// Finds `@Service`, by name so that the builder does not load the package
/// it reads.
const TypeChecker _service = TypeChecker.typeNamedLiterally('Service', inPackage: 'fiber_services');

/// The contracts of the `@Service` classes of [library]: the one interface
/// each implements, which `JobContext.service` reads a job of the file
/// with.
List<InterfaceElement> serviceContractsOf(LibraryElement library) => [
  for (final element in library.classes)
    if (_service.hasAnnotationOf(element))
      if (element.interfaces case [final contract]) contract.element,
];

/// What the code of a task reads of its job: the types it asks of
/// `context.service`, and the helpers of `JobTask` it uses (`log`,
/// `analytika`, `daemon`, `events`).
final class TaskUseFinder extends RecursiveAstVisitor<void> {
  /// The helpers of `JobTask` a background task cannot use.
  static const List<String> _helpers = ['log', 'analytika', 'daemon', 'events'];

  /// The types of `context.service<T>()`, in the order they are written.
  final List<DartType> services = [];

  /// The helpers used, in the order they are first met.
  final List<String> helpers = [];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'service' &&
        _isOfFiber(element: node.realTarget?.staticType?.element, name: 'JobContext')) {
      final arguments = node.typeArguments?.arguments;
      final type = arguments != null && arguments.length == 1 ? arguments.single.type : node.staticType;
      if (type != null) services.add(type);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is GetterElement &&
        _helpers.contains(element.name) &&
        _isOfFiber(element: element.enclosingElement, name: 'JobTask') &&
        !helpers.contains(element.name)) {
      helpers.add(element.name ?? '');
    }
  }

  static bool _isOfFiber({required Element? element, required String name}) =>
      element != null && element.name == name && '${element.library?.uri}'.startsWith('package:fiber_services/');
}
