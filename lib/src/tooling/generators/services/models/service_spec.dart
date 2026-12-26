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
import 'package:fiber_services/src/tooling/generators/services/models/fake_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_key.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';

/// One `@Service` of the app, as the first pass of the builder read it from
/// its source and the second pass writes it.
final class ServiceSpec {
  /// The annotated class.
  final String className;

  /// The library that declares [className].
  final String libraryUri;

  /// The type the service is registered and read as, with its type
  /// arguments, such as `Repository<User>`.
  final String typeName;

  /// The library that declares [typeName].
  final String typeLibraryUri;

  /// Every named type the generated code writes for this service: the
  /// class, the type it is read as and the types of its type arguments.
  final List<TypeReference> references;

  /// The name of its getter in the facade.
  final String name;

  /// The folders between the root of the facades and its file.
  final List<String> folders;

  /// Whether it is created on its first read rather than by
  /// `Services.initialize()`.
  final bool isLazy;

  /// The parameters of its constructor, in order.
  final List<DependencySpec> dependencies;

  /// Whether it overrides `ServiceImpl.initialize()`, which
  /// `Services.initialize()` then awaits once it is created.
  final bool isInitializeDeclared;

  /// The `order` of its annotation, `null` when the annotation sets none.
  final int? order;

  /// Whether it is only given to the services that need it, without a
  /// getter in the facade.
  final bool isInternal;

  /// Whether `Chrono` times its calls, through the traced class of its
  /// [fake].
  final bool isTraced;

  /// The fake of its contract, written into `lib/gen/fakes.g.dart`, `null`
  /// when it has no contract of its own or none a fake can implement.
  final FakeSpec? fake;

  /// The service [className], registered as [typeName].
  const ServiceSpec({
    required this.className,
    required this.libraryUri,
    required this.typeName,
    required this.typeLibraryUri,
    required this.references,
    required this.name,
    required this.folders,
    required this.isLazy,
    required this.dependencies,
    required this.isInitializeDeclared,
    this.order,
    this.isInternal = false,
    this.isTraced = true,
    this.fake,
  });

  /// A service saved by [toJson].
  factory ServiceSpec.fromJson(Map<String, Object?> json) => ServiceSpec(
    className: json['className'] as String? ?? '',
    libraryUri: json['libraryUri'] as String? ?? '',
    typeName: json['typeName'] as String? ?? '',
    typeLibraryUri: json['typeLibraryUri'] as String? ?? '',
    references: [
      for (final reference in json['references'] as List<Object?>? ?? const [])
        if (reference case final Map<String, Object?> saved) TypeReference.fromJson(saved),
    ],
    name: json['name'] as String? ?? '',
    folders: (json['folders'] as List<Object?>? ?? const []).map((folder) => '$folder').toList(),
    isLazy: json['isLazy'] as bool? ?? false,
    dependencies: [
      for (final dependency in json['dependencies'] as List<Object?>? ?? const [])
        if (dependency case final Map<String, Object?> saved) DependencySpec.fromJson(saved),
    ],
    isInitializeDeclared: json['hasInitialize'] as bool? ?? false,
    order: json['order'] as int?,
    isInternal: json['isInternal'] as bool? ?? false,
    isTraced: json['isTraced'] as bool? ?? true,
    fake: switch (json['fake']) {
      final Map<String, Object?> fake => FakeSpec.fromJson(fake),
      _ => null,
    },
  );

  /// The name of the private field of `Services` that holds it, named
  /// after its folders and its getter so that two folders can have a getter
  /// of the same name: `_deviceNetwork` for `Services.device.network`.
  ///
  /// The writer adds a number to it when another service already took it.
  String get slotName => '_${camelCase([...folders, name].join('_'))}';

  /// The class `Services` wraps the service in, `null` when its calls are
  /// not timed.
  String? get tracedClassName => switch (fake) {
    final fake? when isTraced && fake.tracedSource.isNotEmpty => fake.tracedClassName,
    _ => null,
  };

  /// What tells [typeName] apart from a type of the same name declared in
  /// another library, matched against `DependencySpec.typeKey`.
  TypeKey get typeKey => TypeKey(libraryUri: typeLibraryUri, typeName: typeName);

  /// The order `Services.initialize()` starts it in, among the services
  /// that do not need each other: [order], `0` when the annotation sets
  /// none.
  int get startOrder => order ?? 0;

  /// This service, saved between the two passes of the builder.
  Map<String, Object?> toJson() => {
    'className': className,
    'libraryUri': libraryUri,
    'typeName': typeName,
    'typeLibraryUri': typeLibraryUri,
    'references': references.map((reference) => reference.toJson()).toList(),
    'name': name,
    'folders': folders,
    'isLazy': isLazy,
    'dependencies': dependencies.map((dependency) => dependency.toJson()).toList(),
    'hasInitialize': isInitializeDeclared,
    'order': order,
    'isInternal': isInternal,
    'isTraced': isTraced,
    'fake': ?fake?.toJson(),
  };
}
