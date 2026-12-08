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

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'package:fiber_services/src/core/jobs/builder/model/param_codec.dart';
import 'package:fiber_services/src/core/jobs/builder/model/type_reference.dart';
import 'package:fiber_services/src/core/jobs/builder/model/value_kind.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/refusal.dart';

/// Reads the `@Convert` of `database` on a field of a task: the
/// converter that keeps the field, and the types the generated registry
/// imports for it.
final class ConverterReader {
  /// The enums, extension types and converters the fields name.
  final Set<TypeReference> types;

  /// Stops the build, said of the class being read.
  final Refusal refuse;

  /// A reader that adds the types it meets to [types], and refuses a
  /// converter it cannot use with [refuse].
  const ConverterReader({required this.types, required this.refuse});

  /// How the field [field] of [type] is kept through the `@Convert`
  /// [annotation].
  ///
  /// Refuses a converter that is not a public `ColumnConverter` with a
  /// const constructor without argument, that converts another type, or
  /// that stores what a job cannot keep.
  ConverterCodec read({
    required DartObject annotation,
    required DartType type,
    required String field,
  }) {
    final converter = annotation.getField('converter')?.type;
    if (converter is! InterfaceType) {
      refuse('has a @Convert on $field whose converter cannot be read');
    }
    final converterName = converter.element.name ?? '';
    final supertype = converter.allSupertypes
        .where((supertype) => supertype.element.name == 'ColumnConverter')
        .firstOrNull;
    final constructor = converter.element.unnamedConstructor;
    if (supertype == null ||
        converterName.startsWith('_') ||
        constructor == null ||
        !constructor.isConst ||
        constructor.formalParameters.any((p) => p.isRequired)) {
      refuse(
        'has a @Convert on $field whose converter is not a public '
        'ColumnConverter with a const constructor without argument',
      );
    }
    final [converted, storedType] = supertype.typeArguments;
    final library = converter.element.library;
    if (!library.typeSystem.isSubtypeOf(
          library.typeSystem.promoteToNonNull(type),
          converted,
        ) ||
        !library.typeSystem.isSubtypeOf(converted, type)) {
      refuse(
        'keeps $field, a ${type.getDisplayString()}, through $converterName, '
        'which converts a ${converted.getDisplayString()}',
      );
    }
    final stored = ValueKind.of(storedType);
    if (stored == null || !stored.isStoredByConverters) {
      refuse(
        'keeps $field through $converterName, which stores a '
        '${storedType.getDisplayString()}: a converter stores an int, a '
        'double, a String or a Uint8List',
      );
    }
    types.add(TypeReference(name: converterName, libraryUri: '${library.uri}'));
    _addTypeArguments(converter);
    return ConverterCodec(
      converter: '${converter.getDisplayString()}()',
      stored: ValueCodec(stored),
    );
  }

  /// Adds the types [converter] is written with, such as `Money` of
  /// `JsonConverter<Money>`, which the generated code names.
  void _addTypeArguments(InterfaceType converter) {
    for (final argument in converter.typeArguments) {
      if (argument.element case final Element element?) {
        if (element.library case final library? when !library.isDartCore) {
          types.add(
            TypeReference(
              name: element.name ?? '',
              libraryUri: '${library.uri}',
            ),
          );
        }
      }
    }
  }
}
