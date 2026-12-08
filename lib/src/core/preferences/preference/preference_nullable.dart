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

import 'package:fiber_services/src/core/preferences/codecs/nullable_preference_codec.dart';
import 'package:fiber_services/src/core/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/core/preferences/preference/preference.dart';

/// A preference whose value may be missing, `null` while nothing is kept,
/// such as the location to open once signed in.
///
/// It is what the `OrNull` preferences share, such as
/// `PreferenceStringOrNull` and `PreferenceIntOrNull`, which is how an app
/// declares one. Use this type where any of them fits, such as a helper
/// that lists what the user has not answered yet:
///
/// ```dart
/// static final originalUrl = PreferenceStringOrNull(key: 'original_url');
///
/// await AppPreferences.originalUrl.set('/jobs/42');
/// final url = AppPreferences.originalUrl.value ?? '/home'; // '/jobs/42'
/// await AppPreferences.originalUrl.set(null); // null again
///
/// List<PreferenceKey> unanswered(List<PreferenceNullable<Object>> all) =>
///     [for (final preference in all) if (preference.isNull) preference.key];
/// ```
///
/// An app does not build one itself. For a type no `OrNull` preference
/// covers, `PreferenceObjectOrNull` takes its `toJson` and `fromJson`.
abstract base class PreferenceNullable<T extends Object>
    extends Preference<T?> {
  /// The preference kept under [key], `null` while nothing is, its value
  /// turned into JSON by [codec], and kept encrypted when [encrypted] is
  /// `true`.
  PreferenceNullable({
    required String key,
    required PreferenceCodec<T> codec,
    required bool encrypted,
  }) : super(
         key: key,
         defaultValue: null,
         codec: NullablePreferenceCodec(codec),
         encrypted: encrypted,
       );

  /// Whether a value is there.
  bool get hasValue => value != null;

  /// Whether no value is there.
  bool get isNull => value == null;
}
