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

/// One preference of the app and the key it is kept under, as the first
/// pass of the builder read it, so that the second pass finds two
/// preferences kept under the same key.
final class PreferenceKeySpec {
  /// The key the preference is kept under.
  final String key;

  /// The name of the variable of the preference, such as `_themeMode`.
  final String name;

  /// The file and the line the preference is declared at, such as
  /// `lib/src/settings/theme_service.dart:12`.
  final String place;

  /// The model a `PreferenceObject` or a `PreferenceObjectOrNull` keeps,
  /// whose `fromJson` and `toJson` the generated file registers, `null`
  /// for any other preference.
  final TypeReference? model;

  /// The preference [name] kept under [key], declared at [place], which
  /// keeps a [model] when it is an object preference.
  const PreferenceKeySpec({required this.key, required this.name, required this.place, this.model});

  /// A preference saved by [toJson].
  factory PreferenceKeySpec.fromJson(Map<String, Object?> json) => PreferenceKeySpec(
    key: json['key'] as String? ?? '',
    name: json['name'] as String? ?? '',
    place: json['place'] as String? ?? '',
    model: switch (json['model']) {
      final Map<String, Object?> model => TypeReference.fromJson(model),
      _ => null,
    },
  );

  /// Where the preference is declared, such as
  /// `lib/src/settings/theme_service.dart:12 (_themeMode)`.
  String get location => '$place ($name)';

  /// This preference, saved between the two passes of the builder.
  Map<String, Object?> toJson() => {'key': key, 'name': name, 'place': place, 'model': ?model?.toJson()};
}
