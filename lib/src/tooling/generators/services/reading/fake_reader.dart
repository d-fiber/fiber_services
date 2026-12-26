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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/services/models/fake_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/fake_source_builder.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/type_references.dart';

/// The members every object has, which a fake never takes.
const List<String> _objectMembers = ['==', 'hashCode', 'toString', 'noSuchMethod', 'runtimeType'];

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
  final fake = FakeSourceBuilder(className: className, contract: name);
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
