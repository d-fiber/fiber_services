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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/services/models/fake_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/type_references.dart';

/// The members every object has, which a fake never takes.
const Set<String> _objectMembers = {'==', 'hashCode', 'toString', 'noSuchMethod', 'runtimeType'};

/// The fake of [contract], the contract of a service: `FakeCounterService`
/// for `CounterService`, which takes each member of the contract by name in
/// its constructor and throws a `FakeMemberMissingError` naming a member it
/// was not given.
///
/// `null` when no fake can be written from another library: a private or
/// generic contract, a contract with type arguments, or one with a private
/// member, an operator, or a default value written behind an import
/// prefix.
FakeSpec? fakeOf(InterfaceType contract) {
  final element = contract.element;
  final name = element.name;
  if (name == null || element.isPrivate || contract.typeArguments.isNotEmpty || element.typeParameters.isNotEmpty) {
    return null;
  }
  final className = 'Fake$name';
  final getters = <String, GetterElement>{};
  final setters = <String, SetterElement>{};
  final methods = <String, MethodElement>{};
  for (final type in [contract, ...element.allSupertypes]) {
    if (type.isDartCoreObject) continue;
    for (final getter in type.getters) {
      if (!getter.isStatic) getters.putIfAbsent(getter.name ?? '', () => getter);
    }
    for (final setter in type.setters) {
      if (!setter.isStatic) setters.putIfAbsent(setter.name ?? '', () => setter);
    }
    for (final method in type.methods) {
      if (!method.isStatic) methods.putIfAbsent(method.name ?? '', () => method);
    }
  }
  for (final name in _objectMembers) {
    getters.remove(name);
    methods.remove(name);
  }
  final names = [...getters.keys, ...setters.keys, ...methods.keys];
  final isWritable =
      names.every((name) => name.isNotEmpty && !name.startsWith('_')) &&
      methods.values.every((method) => !method.isOperator);
  if (!isWritable) return null;
  final fake = _FakeWriter(className: className, contract: name);
  getters.values.forEach(fake.addGetter);
  setters.values.forEach(fake.addSetter);
  for (final method in methods.values) {
    if (!fake.addMethod(method)) return null;
  }
  if (fake.hasSharedParameter) return null;
  final declared = [...typeReferencesOf(contract), ...fake.references];
  return FakeSpec(
    className: className,
    source: fake.source,
    tracedSource: fake.tracedSource,
    references: _publicReferences(references: declared, library: element.library),
    origins: [for (final reference in declared) reference.libraryUri],
  );
}

/// [references] with each type of another package read from the library
/// [library], the library of the contract, imports it from, such as
/// `package:fiber_observable/fiber_observable.dart` rather than the file of
/// that package that declares it.
List<TypeReference> _publicReferences({required List<TypeReference> references, required LibraryElement library}) {
  final package = _packageOf(library.uri);
  final imported = [
    for (final fragment in library.fragments)
      for (final importedLibrary in fragment.importedLibraries) importedLibrary,
  ];
  TypeReference public(TypeReference reference) {
    final owner = _packageOf(Uri.parse(reference.libraryUri));
    if (owner == null || owner == package || !reference.libraryUri.contains('/src/')) return reference;
    for (final candidate in imported) {
      final exported = candidate.exportNamespace.get2(reference.name);
      if (exported != null &&
          '${exported.library?.uri}' == reference.libraryUri &&
          !'${candidate.uri}'.contains('/src/')) {
        return TypeReference(name: reference.name, libraryUri: '${candidate.uri}');
      }
    }
    return reference;
  }

  return [for (final reference in references) public(reference)];
}

/// The package of [uri], `null` when it is not a `package:` URI.
String? _packageOf(Uri uri) => uri.isScheme('package') ? uri.pathSegments.firstOrNull : null;

/// The parts of a fake, written member by member.
final class _FakeWriter {
  /// The name of the fake.
  final String className;

  /// The name of the contract it implements.
  final String contract;

  /// The fields that keep what the test gave.
  final List<String> fields = [];

  /// The named parameters of the constructor.
  final List<String> parameters = [];

  /// The initializers of the constructor.
  final List<String> initializers = [];

  /// The members of the contract, overridden.
  final List<String> overrides = [];

  /// The members of the contract in the traced class, each passed to the
  /// service, its sync and `Future` methods timed.
  final List<String> tracedOverrides = [];

  /// The names of the methods the traced class times, in order.
  final List<String> timed = [];

  /// The named types the members are written with.
  final List<TypeReference> references = [];

  /// The names of the parameters of the constructor, to find two of the
  /// same name.
  final Set<String> _parameterNames = {};

  /// Whether two members would give the constructor parameters of the same
  /// name, such as a setter `name` and a method `setName`.
  bool hasSharedParameter = false;

  _FakeWriter({required this.className, required this.contract});

  /// The throw of a member [member] that was not given.
  String _missing(String member) => "(throw FakeMemberMissingError(fake: '$className', member: '$member'))";

  /// Keeps the field, the parameter and the initializer of [parameter],
  /// given as a [type].
  void _take({required String parameter, required String type}) {
    hasSharedParameter = hasSharedParameter || !_parameterNames.add(parameter);
    fields.add('final $type _$parameter;');
    parameters.add('$type $parameter');
    initializers.add('_$parameter = $parameter');
  }

  /// Takes the value of [getter], which reads `null` when the test does
  /// not give it and its type allows `null`.
  void addGetter(GetterElement getter) {
    final name = getter.name ?? '';
    final type = getter.returnType;
    references.addAll(typeReferencesOf(type));
    final written = type.getDisplayString();
    if (_isNullable(type)) {
      _take(parameter: name, type: written);
      overrides.add('@override\n$written get $name => _$name;');
    } else {
      _take(parameter: name, type: '$written?');
      overrides.add('@override\n$written get $name => _$name ?? ${_missing(name)};');
    }
    tracedOverrides.add('@override\n$written get $name => _service.$name;');
  }

  /// Takes what [setter] does, as `setName`.
  void addSetter(SetterElement setter) {
    final name = setter.name ?? '';
    final value = setter.formalParameters.first;
    references.addAll(typeReferencesOf(value.type));
    final type = value.type.getDisplayString();
    final parameter = 'set${name[0].toUpperCase()}${name.substring(1)}';
    _take(parameter: parameter, type: 'void Function($type value)?');
    overrides.add('@override\nset $name($type value) => (_$parameter ?? ${_missing(name)})(value);');
    tracedOverrides.add('@override\nset $name($type value) => _service.$name = value;');
  }

  /// Takes what [method] does, as a function of the same signature.
  ///
  /// Gives `false` when a default value of a parameter cannot be written in
  /// the generated file.
  bool addMethod(MethodElement method) {
    final name = method.name ?? '';
    references.addAll(typeReferencesOf(method.type));
    final typeParameters = [
      for (final parameter in method.typeParameters)
        if (parameter.bound case final bound?)
          '${parameter.name} extends ${bound.getDisplayString()}'
        else
          '${parameter.name}',
    ];
    for (final parameter in method.typeParameters) {
      if (parameter.bound case final bound?) references.addAll(typeReferencesOf(bound));
    }
    final generics = typeParameters.isEmpty ? '' : '<${typeParameters.join(', ')}>';
    final positional = <String>[];
    final optional = <String>[];
    final named = <String>[];
    final typeOptional = <String>[];
    final typeNamed = <String>[];
    final arguments = <String>[];
    for (final parameter in method.formalParameters) {
      final parameterName = parameter.name ?? '';
      final type = parameter.type.getDisplayString();
      final defaultValue = switch (parameter.defaultValueCode) {
        final code? => ' = $code',
        null => '',
      };
      if (defaultValue.isNotEmpty) {
        final names = _DefaultNames();
        parameter.constantInitializer?.accept(names);
        if (names.hasPrefix) return false;
        references.addAll(names.references);
      }
      if (parameter.isRequiredPositional) {
        positional.add('$type $parameterName');
        arguments.add(parameterName);
      } else if (parameter.isOptionalPositional) {
        optional.add('$type $parameterName$defaultValue');
        typeOptional.add('$type $parameterName');
        arguments.add(parameterName);
      } else {
        final required = parameter.isRequiredNamed ? 'required ' : '';
        named.add('$required$type $parameterName$defaultValue');
        typeNamed.add('$required$type $parameterName');
        arguments.add('$parameterName: $parameterName');
      }
    }
    String list({required List<String> optional, required List<String> named}) => [
      ...positional,
      if (optional.isNotEmpty) '[${optional.join(', ')}]',
      if (named.isNotEmpty) '{${named.join(', ')}}',
    ].join(', ');
    final returnType = method.returnType.getDisplayString();
    final functionType = '$returnType Function$generics(${list(optional: typeOptional, named: typeNamed)})';
    final typeArguments = method.typeParameters.isEmpty
        ? ''
        : '<${[for (final parameter in method.typeParameters) parameter.name].join(', ')}>';
    _take(parameter: name, type: '$functionType?');
    overrides.add(
      '@override\n$returnType $name$generics(${list(optional: optional, named: named)}) => '
      '(_$name ?? ${_missing(name)})$typeArguments(${arguments.join(', ')});',
    );
    final call = '_service.$name$typeArguments(${arguments.join(', ')})';
    final timing = switch (_timingOf(method.returnType)) {
      _Timing.future => 'Chrono.instance.timeFuture(member: _${name}Member, call: () => $call)',
      _Timing.sync => 'Chrono.instance.timeCall(member: _${name}Member, call: () => $call)',
      _Timing.none => call,
    };
    if (_timingOf(method.returnType) != _Timing.none) timed.add(name);
    tracedOverrides.add('@override\n$returnType $name$generics(${list(optional: optional, named: named)}) => $timing;');
    return true;
  }

  /// The name of the traced class.
  String get tracedClassName => 'Traced$contract';

  /// The source of the traced class, which passes each member to the
  /// service it wraps and times its sync and `Future` methods.
  String get tracedSource {
    final members = [
      for (final name in timed)
        "static const ChronoMember _${name}Member = ChronoMember(service: '$contract', method: '$name');",
    ];
    return '''
/// The [$contract] of the app, each call of a sync or `Future` method timed
/// by `Chrono`.
///
/// The generated `Services` creates it around the service; nothing else
/// does.
final class $tracedClassName implements $contract {
${members.join('\n')}

final $contract _service;

/// The [$contract] [_service], timed.
$tracedClassName(this._service);

${tracedOverrides.join('\n\n')}
}
''';
  }

  /// The source of the fake.
  String get source {
    final constructor = parameters.isEmpty
        ? '$className();'
        : '$className({${parameters.join(', ')}}) : ${initializers.join(', ')};';
    return '''
/// A fake [$contract] for a test.
///
/// It answers with the members given to its constructor, and throws a
/// `FakeMemberMissingError` naming any other. A getter whose type allows
/// `null` reads `null` when it is not given.
final class $className implements $contract {
${fields.join('\n')}

/// A [$contract] made of the members the test gives.
$constructor

${overrides.join('\n\n')}
}
''';
  }
}

/// How the traced class times a method.
enum _Timing {
  /// Until its future completes.
  future,

  /// Until it returns.
  sync,

  /// Not at all: it gives a stream, an observable or a `FutureOr`, which
  /// outlive the call.
  none,
}

/// How a method that returns [type] is timed.
_Timing _timingOf(DartType type) {
  if (type.isDartAsyncFuture) return _Timing.future;
  if (type.isDartAsyncFutureOr || type.isDartAsyncStream) return _Timing.none;
  if (type is InterfaceType &&
      [type, ...type.element.allSupertypes].any(
        (supertype) =>
            supertype.isDartAsyncStream ||
            (supertype.element.name == 'Observable' &&
                '${supertype.element.library.uri}'.startsWith('package:fiber_observable/')),
      )) {
    return _Timing.none;
  }
  return _Timing.sync;
}

/// Whether [type] already allows `null`, so that a getter of that type
/// reads `null` when the test does not give it.
bool _isNullable(DartType type) =>
    type is DynamicType ||
    type is VoidType ||
    type is InvalidType ||
    type.isDartCoreNull ||
    type.nullabilitySuffix != NullabilitySuffix.none;

/// The top-level names a default value is written with, whose libraries
/// the generated file imports.
final class _DefaultNames extends RecursiveAstVisitor<void> {
  /// The names found, with their library.
  final List<TypeReference> references = [];

  /// Whether the default value goes through an import prefix, which the
  /// generated file does not have.
  bool hasPrefix = false;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is PrefixElement) {
      hasPrefix = true;
    } else if (element != null && element.enclosingElement is LibraryElement) {
      final name = switch (element) {
        PropertyAccessorElement(:final variable) => variable.name,
        _ => element.name,
      };
      final library = element.library;
      if (name != null && library != null && !library.isDartCore) {
        references.add(TypeReference(name: name, libraryUri: '${library.uri}'));
      }
    }
    super.visitSimpleIdentifier(node);
  }
}
