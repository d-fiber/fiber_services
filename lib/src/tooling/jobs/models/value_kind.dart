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

import 'package:analyzer/dart/element/type.dart';

/// The JSON shape of a plain value of a task, and the Dart type it is.
///
/// An enum, an extension type and a field with `@Convert` build on these
/// shapes: see `ParamCodec`.
enum ValueKind {
  /// An `int`, kept as itself.
  integer,

  /// A `double`, kept as itself.
  real,

  /// A `bool`, kept as itself.
  boolean,

  /// A `String`, kept as itself.
  text,

  /// A `DateTime`, kept as microseconds since the epoch, read back in UTC.
  dateTime,

  /// A `Duration`, kept as microseconds.
  duration,

  /// A `Uint8List`, kept in base64.
  bytes;

  /// The kind of [type], `null` when it is no plain value a job stores,
  /// an enum among them.
  ///
  /// ```dart
  /// ValueKind.of(typeProvider.intType); // ValueKind.integer
  /// ```
  static ValueKind? of(DartType type) => switch (type) {
    _ when type.isDartCoreInt => integer,
    _ when type.isDartCoreDouble => real,
    _ when type.isDartCoreBool => boolean,
    _ when type.isDartCoreString => text,
    InterfaceType(:final element) when element.library.isDartCore =>
      switch (element.name) {
        'DateTime' => dateTime,
        'Duration' => duration,
        _ => null,
      },
    InterfaceType(:final element)
        when element.name == 'Uint8List' &&
            '${element.library.uri}' == 'dart:typed_data' =>
      bytes,
    _ => null,
  };

  /// Whether a `ColumnConverter` may store a value of this kind, as the
  /// tables of `database` do: an int, a double, a String or bytes.
  bool get isStoredByConverters =>
      this == integer || this == real || this == text || this == bytes;
}
