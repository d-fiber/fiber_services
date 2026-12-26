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
import 'package:analyzer/source/line_info.dart';
import 'package:fiber_services/src/tooling/generators/permissions/models/permission_use.dart';
import 'package:fiber_services/src/tooling/generators/permissions/reading/permission_use_error.dart';

/// Finds every use of the `permissions` getter of a service in one file,
/// with the options of each `request`.
///
/// ```dart
/// final uses = PermissionReader.usesOf(unit: unit, file: 'lib/src/scan/scan_service.dart');
/// ```
final class PermissionReader extends RecursiveAstVisitor<void> {
  /// The file read, from the package folder.
  final String file;

  final LineInfo _lines;

  /// The uses found, in the order of the file.
  final List<PermissionUse> _uses = [];

  /// The uses the build cannot read, in the order of the file.
  final List<PermissionUseError> _errors = [];

  PermissionReader._({required this.file, required this._lines});

  /// Whether [source] may use `permissions`, read before resolving it.
  static bool mayUse(String source) => source.contains('permissions');

  /// The uses of [unit], the file [file].
  ///
  /// Throws a [PermissionUseError] for the first use the build cannot read.
  static List<PermissionUse> usesOf({required CompilationUnit unit, required String file}) {
    final reader = PermissionReader._(file: file, lines: unit.lineInfo);
    unit.accept(reader);
    if (reader._errors.isNotEmpty) throw reader._errors.first;
    return reader._uses;
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name == 'permissions' && _isPermissionsGetter(node.element)) _read(node);
    super.visitSimpleIdentifier(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'request' &&
        node.argumentList.arguments.isNotEmpty &&
        _isPart(node.realTarget?.staticType?.element) &&
        _kindOf(node.realTarget) == null) {
      _refuse(node, PermissionUseError.partMessage);
    }
    super.visitMethodInvocation(node);
  }

  void _read(SimpleIdentifier getter) {
    final access = switch (getter.parent) {
      final PrefixedIdentifier prefixed when prefixed.prefix == getter => prefixed,
      final PropertyAccess property when property.propertyName == getter => property.parent,
      final AstNode parent => parent,
      null => null,
    };
    switch (access) {
      case PrefixedIdentifier(:final identifier):
        _add(node: access, kind: identifier.name);
      case PropertyAccess(:final propertyName):
        _add(node: access, kind: propertyName.name);
      case MethodInvocation(:final methodName) when _isOnPermissions(access, getter: getter):
        if (methodName.name != 'requestAll' && methodName.name != 'openSettings') {
          _refuse(access, PermissionUseError.keptMessage);
        }
      case _:
        _refuse(getter, PermissionUseError.keptMessage);
    }
  }

  static bool _isOnPermissions(MethodInvocation invocation, {required SimpleIdentifier getter}) =>
      invocation.target == getter ||
      (invocation.target is PropertyAccess && (invocation.target! as PropertyAccess).propertyName == getter);

  void _add({required Expression node, required String kind}) {
    final parent = node.parent;
    final variants = switch (parent) {
      MethodInvocation(:final target, :final methodName) when target == node && methodName.name == 'request' =>
        _variantsOf(kind: kind, request: parent),
      MethodInvocation(:final target) when target == node => const <String>[],
      PropertyAccess(:final target) when target == node => const <String>[],
      _ => _requestDefaults(kind),
    };
    _uses.add(
      PermissionUse(
        kind: kind,
        owner: _ownerOf(node),
        file: file,
        line: _lines.getLocation(node.offset).lineNumber,
        variants: variants,
      ),
    );
  }

  /// The class [node] is in, or the class its extension is on.
  static String _ownerOf(AstNode node) {
    for (AstNode? parent = node; parent != null; parent = parent.parent) {
      switch (parent) {
        case final ClassDeclaration declaration:
          return declaration.namePart.typeName.lexeme;
        case final ExtensionDeclaration declaration:
          return declaration.onClause?.extendedType.toSource() ?? '';
      }
    }
    return '';
  }

  /// The variants of `request()` without options, for a part passed along,
  /// such as to `requestAll`.
  static List<String> _requestDefaults(String kind) => switch (kind) {
    'location' => const ['precise'],
    'calendar' => const ['full'],
    'bluetooth' => const ['scan', 'connect'],
    _ => const <String>[],
  };

  List<String> _variantsOf({required String kind, required MethodInvocation request}) {
    final options = {
      for (final argument in request.argumentList.arguments)
        if (argument is NamedArgument) argument.name.lexeme: _constantOf(argument.argumentExpression),
    };
    return switch (kind) {
      'location' => [
        switch (options['precision']) {
          'approximate' => 'approximate',
          _ => 'precise',
        },
        if (options['isAlways'] == 'true') 'always',
      ],
      'calendar' => [if (options['isWriteOnly'] == 'true') 'writeOnly' else 'full'],
      'bluetooth' => switch (options['uses']) {
        final String uses => uses.split(','),
        _ => const ['scan', 'connect'],
      },
      _ => const <String>[],
    };
  }

  /// The value of the constant [expression]: `true`, `false`, the name of
  /// an enum value, or the names of a list of them joined by commas; null
  /// after reporting an error when it is not a constant.
  String? _constantOf(Expression expression) {
    switch (expression) {
      case BooleanLiteral(:final value):
        return '$value';
      case ListLiteral(:final elements):
        final names = [
          for (final element in elements)
            if (element is Expression) _enumNameOf(element),
        ];
        if (names.every((name) => name != null)) return names.join(',');
      case final Expression value:
        if (_enumNameOf(value) case final String name) return name;
    }
    _refuse(expression, PermissionUseError.optionMessage);
    return null;
  }

  static String? _enumNameOf(Expression expression) {
    final element = switch (expression) {
      PrefixedIdentifier(:final identifier) => identifier.element,
      PropertyAccess(:final propertyName) => propertyName.element,
      DotShorthandPropertyAccess(:final propertyName) => propertyName.element,
      SimpleIdentifier(:final element) => element,
      _ => null,
    };
    final variable = switch (element) {
      final GetterElement getter => getter.variable,
      final FieldElement field => field,
      _ => null,
    };
    return variable is FieldElement && variable.isEnumConstant ? variable.name : null;
  }

  static String? _kindOf(Expression? target) => switch (target) {
    PrefixedIdentifier(:final prefix, :final identifier) when _isPermissionsGetter(prefix.element) => identifier.name,
    PropertyAccess(:final target, :final propertyName) when _isGetterAccess(target) => propertyName.name,
    _ => null,
  };

  static bool _isGetterAccess(Expression? target) => switch (target) {
    SimpleIdentifier(:final element) => _isPermissionsGetter(element),
    PropertyAccess(:final propertyName) => _isPermissionsGetter(propertyName.element),
    _ => false,
  };

  void _refuse(AstNode node, String message) =>
      _errors.add(PermissionUseError(file: file, line: _lines.getLocation(node.offset).lineNumber, message: message));

  static bool _isPermissionsGetter(Element? element) =>
      element is GetterElement &&
      element.name == 'permissions' &&
      element.enclosingElement.name == 'ServiceImpl' &&
      _isOfFiber(element);

  static bool _isPart(Element? element) =>
      element is InterfaceElement &&
      _isOfFiber(element) &&
      (element.name == 'PermissionPart' ||
          element.allSupertypes.any((supertype) => supertype.element.name == 'PermissionPart'));

  static bool _isOfFiber(Element element) => '${element.library?.uri}'.startsWith('package:fiber_services/');
}
