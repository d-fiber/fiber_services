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

import 'package:fiber_services/src/core/preferences/codecs/double_preference_codec.dart';
import 'package:fiber_services/src/core/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_number.dart';

/// A `double` kept between two launches, between its `min` and its `max`
/// when they are given, such as the scale of the text chosen by the user.
///
/// ```dart
/// static final textScale =
///     PreferenceDouble(key: 'text_scale', defaultValue: 1, min: 0.8, max: 2);
///
/// await AppPreferences.textScale.update((scale) => scale + 0.1); // at most 2
/// ```
final class PreferenceDouble extends PreferenceNumber<double> {
  static const PreferenceCodec<double> _codec = DoublePreferenceCodec();

  /// The `double` kept under [key], [defaultValue] while nothing is, kept
  /// between [min] and [max]: a value set or read out of them becomes the
  /// nearest bound, and a value that is not a number becomes
  /// [defaultValue] when a bound is given. It is kept encrypted when
  /// [encrypted] is `true`.
  ///
  /// Throws a [PreferenceInvalidBoundsError] when a bound is not a number,
  /// [min] is greater than [max], or [defaultValue] is out of them.
  PreferenceDouble({
    required String key,
    double defaultValue = 0,
    double? min,
    double? max,
    bool encrypted = false,
  }) : super(
         key: key,
         defaultValue: defaultValue,
         min: min,
         max: max,
         codec: _codec,
         encrypted: encrypted,
       );

  /// [value] kept in the bounds, and [defaultValue] for a value that is not
  /// a number when a bound is given, since no bound is nearer to it.
  @override
  double normalize(double value) =>
      value.isNaN && isBounded ? defaultValue : super.normalize(value);
}
