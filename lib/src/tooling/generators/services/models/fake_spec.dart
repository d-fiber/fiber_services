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

import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';

/// The fake of the contract of a service, written in the first pass where
/// the contract is resolved, and gathered into `lib/gen/fakes.g.dart` by the
/// second.
final class FakeSpec {
  /// The name of the fake, `Fake` and the name of the contract.
  final String className;

  /// The Dart source of the fake class.
  final String source;

  /// The Dart source of the traced class, `Traced` and the name of the
  /// contract, written into `lib/gen/traced.g.dart` with the same types.
  final String tracedSource;

  /// The named types [source] is written with, each with the library the
  /// generated file imports it from.
  final List<TypeReference> references;

  /// The library that declares each of [references], in the same order, so
  /// that one type imported from two public libraries is still one type.
  final List<String> origins;

  /// The fake [className], written as [source] with [references] declared
  /// in [origins].
  const FakeSpec({
    required this.className,
    required this.source,
    required this.references,
    required this.origins,
    this.tracedSource = '',
  });

  /// The name of the traced class: `TracedCounterService` for the fake
  /// `FakeCounterService`.
  String get tracedClassName => 'Traced${className.substring('Fake'.length)}';

  /// The fake saved as [json] by [toJson].
  factory FakeSpec.fromJson(Map<String, Object?> json) => FakeSpec(
    className: json['className'] as String? ?? '',
    source: json['source'] as String? ?? '',
    tracedSource: json['tracedSource'] as String? ?? '',
    references: [
      for (final reference in json['references'] as List<Object?>? ?? const [])
        if (reference case final Map<String, Object?> saved) TypeReference.fromJson(saved),
    ],
    origins: (json['origins'] as List<Object?>? ?? const []).map((origin) => '$origin').toList(),
  );

  /// The fake as JSON, for the file the first pass saves.
  Map<String, Object?> toJson() => {
    'className': className,
    'source': source,
    'tracedSource': tracedSource,
    'references': references.map((reference) => reference.toJson()).toList(),
    'origins': origins,
  };
}
