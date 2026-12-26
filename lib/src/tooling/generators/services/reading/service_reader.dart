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
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/fake_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_class.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_declaration_error.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_options.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/traced_defaults.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/type_references.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

/// Reads the `@Service` classes of a resolved library, which the first pass
/// of the builder saves and the second pass writes `Services` from.
///
/// [root] is the folder the facades start from (`lib` by default, a first
/// `src` folder skipped): a service in `lib/src/app/` is read with
/// `Services.app`.
final class ServiceReader {
  /// Finds `@Service()`, by name so that the builder does not load the
  /// package it reads.
  static const TypeChecker _service = TypeChecker.typeNamedLiterally('Service', inPackage: 'fiber_services');

  /// `Service(`, also behind an import prefix as in `@app.Service()`, or a
  /// `part` directive, whose file may hold a service.
  static final RegExp _mayDeclare = RegExp(r'''\bService\s*\(|\bpart\s+['"]''');

  /// The folder the facades start from, relative to the package.
  final String root;

  /// A reader whose facades start at [root].
  const ServiceReader(this.root);

  /// Whether [source] may hold a `@Service()`, read as text before the
  /// analyzer resolves the library, which is what costs the most in a
  /// build: most files of an app are screens and models, never resolved.
  ///
  /// A library with a `part` is always resolved, since the service may be
  /// declared in the part.
  static bool mayDeclareService(String source) => _mayDeclare.hasMatch(source);

  /// The services declared in [library], whose file is at [path], relative
  /// to the package.
  ///
  /// Throws a [ServiceDeclarationError] when a class cannot be a service:
  /// private, abstract, generic, not a `ServiceImpl`, lazy with something
  /// to await or with an order, internal with a name, with nothing to
  /// create it with, or outside of [root].
  List<ServiceSpec> servicesOf({required LibraryElement library, required String path}) => [
    for (final element in library.classes)
      if (_service.firstAnnotationOf(element) case final annotation?)
        _specOf(service: ServiceClass(element), options: ServiceOptions(ConstantReader(annotation)), path: path),
  ];

  /// What the second pass needs to know of [service], annotated with
  /// [options], whose file is at [path].
  ServiceSpec _specOf({required ServiceClass service, required ServiceOptions options, required String path}) {
    service
      ..checkBuildable()
      ..checkServiceImpl();
    final element = service.element;
    final type = service.registeredType;
    final typeName = type.getDisplayString();
    final name = options.getterName(typeName: typeName, element: element);
    final dependencies = service.dependencies;
    options.check(service);
    final fake = type.element == element ? null : fakeOf(type);
    if (fake != null && options.isTraced) checkTracedDefaults(service: element, contract: type);
    return ServiceSpec(
      className: service.name,
      libraryUri: '${element.library.uri}',
      typeName: typeName,
      typeLibraryUri: '${type.element.library.uri}',
      references: [
        TypeReference(name: service.name, libraryUri: '${element.library.uri}'),
        ...typeReferencesOf(type),
      ],
      name: name,
      folders: _foldersOf(element: element, path: path),
      isLazy: options.isLazy,
      dependencies: dependencies,
      isInitializeDeclared: service.isInitializeDeclared,
      order: options.order,
      isInternal: options.isInternal,
      isTraced: options.isTraced,
      fake: fake,
    );
  }

  /// The folders between [root] and the file at [path] of [element], a
  /// first `src` folder skipped.
  ///
  /// Throws a [ServiceOutsideRootError] when the file is not under [root].
  List<String> _foldersOf({required ClassElement element, required String path}) {
    final folder = p.posix.dirname(path);
    if (folder != root && !p.posix.isWithin(root, folder)) {
      throw ServiceOutsideRootError(element: element, folder: folder, root: root);
    }
    final folders = [
      for (final name in p.posix.split(p.posix.relative(folder, from: root)))
        if (name != '.') name,
    ];
    return folders.firstOrNull == 'src' ? folders.sublist(1) : folders;
  }
}
