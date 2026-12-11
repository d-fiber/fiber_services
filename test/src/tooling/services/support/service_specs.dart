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

import 'package:fiber_services/src/tooling/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/services/models/type_reference.dart';

/// A service [className] of the library `package:app/<className>.dart`,
/// read as [typeName] (itself by default) and named [name] (its class in
/// lowerCamelCase by default), as the first pass of the builder would
/// save it.
ServiceSpec serviceSpec({
  required String className,
  String? typeName,
  String? name,
  List<String> folders = const [],
  bool isLazy = false,
  List<DependencySpec> dependencies = const [],
  bool isInitDeclared = false,
  bool isDisposeDeclared = false,
  int? order,
  bool isInternal = false,
}) => ServiceSpec(
  className: className,
  libraryUri: 'package:app/$className.dart',
  typeName: typeName ?? className,
  typeLibraryUri: 'package:app/${typeName ?? className}.dart',
  references: [
    TypeReference(name: className, libraryUri: 'package:app/$className.dart'),
    if (typeName != null && typeName != className)
      TypeReference(name: typeName, libraryUri: 'package:app/$typeName.dart'),
  ],
  name: name ?? className[0].toLowerCase() + className.substring(1),
  folders: folders,
  isLazy: isLazy,
  dependencies: dependencies,
  isInitDeclared: isInitDeclared,
  isDisposeDeclared: isDisposeDeclared,
  order: order,
  isInternal: isInternal,
);

/// A named parameter [name] of the type [type] of
/// `package:app/<type>.dart`, required unless [isRequired] is `false`.
DependencySpec needs({required String name, required String type, bool isRequired = true}) => DependencySpec(
  name: name,
  typeName: type,
  typeLibraryUri: 'package:app/$type.dart',
  isNamed: true,
  isRequired: isRequired,
  isNullable: !isRequired,
);
