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
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/param_codec.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/param_spec.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/value_kind.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/converter_reader.dart';
import 'package:fiber_services/src/tooling/shared/names/library_names.dart';
import 'package:fiber_services/src/tooling/shared/refusal.dart';
import 'package:source_gen/source_gen.dart';

/// Reads the parameters of the constructor of one `@Job` class, each the
/// field it sets, and refuses a field the registry could not store.
final class FieldReader {
  /// The types a field of a task may have, as the refusals list them.
  static const String allowedTypes =
      'int, double, bool, String, DateTime, Duration, Uint8List, an enum, or '
      'an extension type over one of them, nullable or not, or a type kept '
      'by a @Convert of database';

  /// Finds `@Convert` of `database`.
  static const TypeChecker _convert = TypeChecker.typeNamedLiterally('Convert', inPackage: 'fiber_database');

  /// The class whose fields are read.
  final ClassElement element;

  /// How the file of the class names the types of its fields.
  final LibraryNames names;

  /// The prefix the file names `JobParams` with, such as `jobs.`, or empty.
  final String ownPrefix;

  /// Stops the build, said of the class being read.
  final Refusal refuse;

  /// A reader of the fields of [element], which writes the types they name
  /// as [names] says, and refuses with [refuse].
  const FieldReader({required this.element, required this.names, required this.ownPrefix, required this.refuse});

  /// The spec of [parameter] and of the field it sets.
  ParamSpec read(FormalParameterElement parameter) {
    final name = parameter.name ?? '';
    if (parameter is! FieldFormalParameterElement) {
      refuse(
        'takes $name, which is not `this.$name`: the registry stores the '
        'fields and builds the task back with them, so each parameter of the '
        'constructor sets the field of its name',
      );
    }
    if (name.startsWith('_')) {
      refuse(
        'has the private field $name, which the generated registry cannot '
        'read: make it public',
      );
    }
    final type = parameter.type;
    return ParamSpec(
      name: name,
      isNamed: parameter.isNamed,
      isNullable: type.nullabilitySuffix == NullabilitySuffix.question,
      codec: _codecOf(type: type, field: name),
      defaultValue: parameter.defaultValueCode,
    );
  }

  ParamCodec _codecOf({required DartType type, required String field}) {
    final declaration = element.getField(field);
    if (declaration != null) {
      if (_convert.firstAnnotationOf(declaration) case final converter?) {
        return ConverterReader(
          names: names,
          ownPrefix: ownPrefix,
          refuse: refuse,
        ).read(annotation: converter, type: type, field: field);
      }
    }
    Never refuseType() => refuse(
      'has the field $field of type ${type.getDisplayString()}, which a job '
      'cannot store. A field of a task is $allowedTypes. Keep a list or an '
      'object as a String you encode, or add @Convert with a ColumnConverter',
    );
    if (type.element case final ExtensionTypeElement extensionType) {
      return _extensionCodecOf(extensionType: extensionType, refuseType: refuseType);
    }
    return _wrappableCodecOf(type: type, refuseType: refuseType);
  }

  ExtensionCodec _extensionCodecOf({
    required ExtensionTypeElement extensionType,
    required Never Function() refuseType,
  }) {
    final representation = extensionType.representation;
    final wrapped = representation.type;
    final typeName = extensionType.name ?? '';
    if (wrapped.nullabilitySuffix == NullabilitySuffix.question ||
        typeName.startsWith('_') ||
        !representation.isPublic) {
      refuseType();
    }
    final inner = _wrappableCodecOf(type: wrapped, refuseType: refuseType);
    final constructor = extensionType.primaryConstructor;
    return ExtensionCodec(
      typeName: names.of(element: extensionType, refuse: refuse),
      representation: representation.name ?? '',
      wrapped: inner,
      isConstructible: constructor.name == 'new' && constructor.isPublic,
    );
  }

  WrappableCodec _wrappableCodecOf({required DartType type, required Never Function() refuseType}) {
    if (type case InterfaceType(element: final EnumElement enumeration)) {
      final enumName = enumeration.name ?? '';
      if (enumName.startsWith('_')) {
        refuseType();
      }
      return EnumCodec(names.of(element: enumeration, refuse: refuse));
    }
    return ValueCodec(kind: ValueKind.of(type) ?? refuseType(), ownPrefix: ownPrefix);
  }
}
