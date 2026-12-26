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

import 'package:fiber_services/src/tooling/generators/services/models/type_key.dart';

/// One parameter of the constructor of a service, as the first pass of the
/// builder read it.
final class DependencySpec {
  /// The name the parameter is passed by when [isNamed].
  final String name;

  /// Its type without `?`, which names the service it receives.
  final String typeName;

  /// The library that declares [typeName], empty for a type that no
  /// library declares, such as a function type.
  final String typeLibraryUri;

  /// Whether it is passed by its name rather than by its position.
  final bool isNamed;

  /// Whether the call must give it.
  final bool isRequired;

  /// Whether it accepts `null`, so that a service that is not registered
  /// gives `null` rather than an error.
  final bool isNullable;

  /// The parameter [name], of type [typeName] declared in [typeLibraryUri].
  const DependencySpec({
    required this.name,
    required this.typeName,
    required this.typeLibraryUri,
    required this.isNamed,
    required this.isRequired,
    required this.isNullable,
  });

  /// A parameter saved by [toJson].
  factory DependencySpec.fromJson(Map<String, Object?> json) => DependencySpec(
    name: json['name'] as String? ?? '',
    typeName: json['typeName'] as String? ?? '',
    typeLibraryUri: json['typeLibraryUri'] as String? ?? '',
    isNamed: json['isNamed'] as bool? ?? true,
    isRequired: json['isRequired'] as bool? ?? true,
    isNullable: json['isNullable'] as bool? ?? false,
  );

  /// What tells its type apart from a type of the same name declared in
  /// another library, matched against `ServiceSpec.typeKey`.
  TypeKey get typeKey => TypeKey(libraryUri: typeLibraryUri, typeName: typeName);

  /// This parameter, saved between the two passes of the builder.
  Map<String, Object?> toJson() => {
    'name': name,
    'typeName': typeName,
    'typeLibraryUri': typeLibraryUri,
    'isNamed': isNamed,
    'isRequired': isRequired,
    'isNullable': isNullable,
  };
}
