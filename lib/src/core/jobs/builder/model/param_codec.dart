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

import 'package:fiber_services/src/core/jobs/builder/model/value_kind.dart';

/// How one field of a task is written to its JSON and read back, as Dart
/// code of the generated registry.
sealed class ParamCodec {
  const ParamCodec();

  /// The code of the JSON value of [value], the code of a value of the
  /// field that is not null.
  String encode(String value);

  /// The code of the value of the field read from [json], the code of a
  /// JSON value that is not null.
  String decode(String json);

  /// Whether the code uses `base64Encode` or `base64Decode`.
  bool get usesBase64;
}

/// How a value is kept that an extension type may wrap: a plain value or
/// an enum.
sealed class WrappableCodec extends ParamCodec {
  const WrappableCodec();
}

/// A plain value, kept in the JSON shape of its [kind].
final class ValueCodec extends WrappableCodec {
  /// The shape of the value.
  final ValueKind kind;

  /// A value of [kind].
  const ValueCodec(this.kind);

  @override
  bool get usesBase64 => kind == ValueKind.bytes;

  @override
  String encode(String value) => switch (kind) {
    ValueKind.integer ||
    ValueKind.real ||
    ValueKind.boolean ||
    ValueKind.text => value,
    ValueKind.dateTime => '$value.microsecondsSinceEpoch',
    ValueKind.duration => '$value.inMicroseconds',
    ValueKind.bytes => 'base64Encode($value)',
  };

  @override
  String decode(String json) => switch (kind) {
    ValueKind.integer => '($json as int)',
    ValueKind.real => '($json as num).toDouble()',
    ValueKind.boolean => '($json as bool)',
    ValueKind.text => '($json as String)',
    ValueKind.dateTime =>
      'DateTime.fromMicrosecondsSinceEpoch($json as int, isUtc: true)',
    ValueKind.duration => 'Duration(microseconds: $json as int)',
    ValueKind.bytes => 'base64Decode($json as String)',
  };
}

/// A value of the enum [typeName], kept as the name of the value.
final class EnumCodec extends WrappableCodec {
  /// The name of the enum, as the generated code writes it.
  final String typeName;

  /// A value of the enum [typeName].
  const EnumCodec(this.typeName);

  @override
  bool get usesBase64 => false;

  @override
  String encode(String value) => '$value.name';

  @override
  String decode(String json) => '$typeName.values.byName($json as String)';
}

/// An extension type over a value, kept as what it wraps.
final class ExtensionCodec extends ParamCodec {
  /// The name of the extension type.
  final String typeName;

  /// The name of its representation field.
  final String representation;

  /// How the value it wraps is kept.
  final WrappableCodec wrapped;

  /// Whether its unnamed constructor is public.
  final bool isConstructible;

  /// The extension type [typeName], whose representation [representation]
  /// is kept through [wrapped], built back with its unnamed constructor
  /// when [isConstructible], or by a cast otherwise.
  const ExtensionCodec({
    required this.typeName,
    required this.representation,
    required this.wrapped,
    required this.isConstructible,
  });

  @override
  bool get usesBase64 => wrapped.usesBase64;

  @override
  String encode(String value) => wrapped.encode('$value.$representation');

  @override
  String decode(String json) {
    final inner = wrapped.decode(json);
    return isConstructible ? '$typeName($inner)' : '($inner as $typeName)';
  }
}

/// A value kept through a `ColumnConverter` of `database`, as the value
/// its converter stores.
final class ConverterCodec extends ParamCodec {
  /// The code that creates the converter, such as `UriConverter()`.
  final String converter;

  /// How the value the converter stores is kept.
  final ValueCodec stored;

  /// A value kept by `const` [converter], which stores it through
  /// [stored].
  const ConverterCodec({required this.converter, required this.stored});

  @override
  bool get usesBase64 => stored.usesBase64;

  @override
  String encode(String value) =>
      stored.encode('const $converter.toSql($value)');

  @override
  String decode(String json) =>
      'const $converter.fromSql(${stored.decode(json)})';
}
