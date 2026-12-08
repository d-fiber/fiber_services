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

import 'package:fiber_services/src/core/preferences/codecs/enumeration_preference_codec.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_nullable.dart';

/// One value of an enum kept between two launches that may be missing,
/// `null` while nothing is kept, such as a theme the user forced, the app
/// following the system while there is none.
///
/// The value is kept by its name, as `PreferenceEnumeration` keeps it, so
/// adding or reordering the values of the enum keeps what was saved. A
/// name that no value has anymore reads `null`.
///
/// ```dart
/// static final forcedTheme = PreferenceEnumerationOrNull(
///   key: 'forced_theme',
///   values: ThemeMode.values,
/// );
///
/// final theme = AppPreferences.forcedTheme.value ?? ThemeMode.system;
/// ```
final class PreferenceEnumerationOrNull<T extends Enum>
    extends PreferenceNullable<T> {
  final List<T> _values;

  /// The value kept under `key`, among `values`, `null` while nothing is,
  /// and kept encrypted when `encrypted` is `true`.
  ///
  /// Throws a [PreferenceInvalidValuesError] when `values` is empty.
  PreferenceEnumerationOrNull({
    required String key,
    required List<T> values,
    bool encrypted = false,
  }) : this._(
         key: key,
         values: _checked(key: key, values: values),
         encrypted: encrypted,
       );

  PreferenceEnumerationOrNull._({
    required String key,
    required List<T> values,
    required bool encrypted,
  }) : _values = values,
       super(
         key: key,
         codec: EnumerationPreferenceCodec(values),
         encrypted: encrypted,
       );

  /// A value left out of the values declared is `null`, as it would read
  /// once kept.
  @override
  T? normalize(T? value) => _values.contains(value) ? value : null;

  /// [values], unmodifiable, once it checked that they are not empty.
  static List<E> _checked<E extends Enum>({
    required String key,
    required List<E> values,
  }) {
    if (values.isEmpty) {
      throw PreferenceInvalidValuesError(
        key: PreferenceKey(key),
        values: values,
        defaultValue: null,
      );
    }
    return List<E>.unmodifiable(values);
  }
}
