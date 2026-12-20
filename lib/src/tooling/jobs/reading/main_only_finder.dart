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

/// Finds, in the code of a background task, the first name of what only
/// the main isolate has: a widget or the layers that draw it, or a
/// singleton the app starts there.
///
/// It reads the code of the class only, not the functions it calls, so a
/// worker can still meet such a name deeper down:
/// "Where tasks run" of the guide of fiber_services says what a background task may
/// use.
final class MainOnlyFinder extends RecursiveAstVisitor<void> {
  /// The folders of `package:flutter/src/` that draw the screens, and
  /// need the binding of the main isolate.
  static const List<String> _screenLayers = ['widgets', 'material', 'cupertino', 'rendering', 'scheduler'];

  /// The singletons the app starts on the main isolate, by the package
  /// that declares them.
  static const Map<String, String> _singletons = {
    'Logan': 'package:fiber_log/',
    'Analytika': 'package:fiber_services_analytika/',
    'Jobs': 'package:fiber_services/src/jobs/',
    'EventHub': 'package:fiber_services/src/events/',
  };

  /// The class the builder of `fiber_services` writes, which reaches the
  /// services of the main isolate.
  static const String _services = 'Services';

  /// What the code names first that only the main isolate has, `null`
  /// when it names nothing of the kind.
  String? found;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    found ??= _mainOnly(name: node.name, element: node.element);
  }

  @override
  void visitNamedType(NamedType node) {
    found ??= _mainOnly(name: node.name.lexeme, element: node.element);
    super.visitNamedType(node);
  }

  /// What [name], resolved to [element], is when only the main isolate has
  /// it, `null` otherwise.
  static String? _mainOnly({required String name, required Element? element}) {
    final library = '${element?.library?.uri}';
    if (name == _services && (element == null || library.endsWith('/gen/services.g.dart'))) {
      return 'Services, the services of the app';
    }
    if (element is! InterfaceElement && element is! TopLevelFunctionElement) {
      return null;
    }
    if (_singletons[name] case final package? when library.startsWith(package)) {
      return '$name, a singleton the app starts on the main isolate';
    }
    for (final layer in _screenLayers) {
      if (library.startsWith('package:flutter/src/$layer/')) {
        return '$name, from the $layer layer of Flutter, which draws the '
            'screens';
      }
    }
    return null;
  }
}
