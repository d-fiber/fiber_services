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

import 'package:fiber_services/src/tooling/generators/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';

/// The library the startup services are declared in, imported by the
/// generated file next to it.
const String _library = 'startup_services.dart';

/// The services of `startup_services.dart`, as the first pass of the
/// builder would read them, from which `startup_services.g.dart` is
/// generated.
List<ServiceSpec> startupSpecs() => [
  _spec(className: 'FirstService', isInitializeDeclared: true, order: -1),
  _spec(className: 'SlowService', isInitializeDeclared: true),
  _spec(className: 'FlakyService', isInitializeDeclared: true),
  _spec(className: 'PlainService'),
  _spec(className: 'HiddenService', isInternal: true),
  _spec(
    className: 'DependentService',
    isInitializeDeclared: true,
    dependencies: [
      _dependency(name: 'slow', typeName: 'SlowService', isNamed: true),
      _dependency(name: 'flaky', typeName: 'FlakyService', isNamed: true),
      _dependency(name: 'hidden', typeName: 'HiddenService', isNamed: true),
    ],
  ),
  _spec(
    className: 'LazyService',
    isLazy: true,
    dependencies: [_dependency(name: 'plain', typeName: 'PlainService', isNamed: false)],
  ),
  _spec(className: 'NotesService', isInitializeDeclared: true),
];

ServiceSpec _spec({
  required String className,
  bool isInitializeDeclared = false,
  bool isLazy = false,
  bool isInternal = false,
  int? order,
  List<DependencySpec> dependencies = const [],
}) => ServiceSpec(
  className: className,
  libraryUri: _library,
  typeName: className,
  typeLibraryUri: _library,
  references: [TypeReference(name: className, libraryUri: _library)],
  name: className[0].toLowerCase() + className.substring(1, className.length - 'Service'.length),
  folders: const [],
  isLazy: isLazy,
  dependencies: dependencies,
  isInitializeDeclared: isInitializeDeclared,
  order: order,
  isInternal: isInternal,
);

DependencySpec _dependency({required String name, required String typeName, required bool isNamed}) => DependencySpec(
  name: name,
  typeName: typeName,
  typeLibraryUri: _library,
  isNamed: isNamed,
  isRequired: true,
  isNullable: false,
);
