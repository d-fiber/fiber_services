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

import 'package:fiber_services/src/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/preferences/codecs/primitive_preference_codec.dart';
import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/preference/numbers/preference_number.dart';
import 'package:fiber_services/src/preferences/preference/numbers/web_safe_int.dart';

/// An `int` kept between two launches, between its `min` and its `max`
/// when they are given, such as the number of launches of the app.
///
/// ```dart
/// final PreferenceInt _launchCount = PreferenceInt(key: 'launch_count', min: 0);
///
/// await _launchCount.update((count) => count + 1);
/// ```
final class PreferenceInt extends PreferenceNumber<int> {
  static const PreferenceCodec<int> _codec = PrimitivePreferenceCodec<int>();

  /// The `int` kept under [key], [defaultValue] while nothing is, kept between
  /// [min] and [max]: a value set or read out of them becomes the nearest
  /// bound.
  ///
  /// Throws a [PreferenceInvalidBoundsError] when [min] is greater than [max],
  /// or [defaultValue] is out of them.
  PreferenceInt({required String key, int defaultValue = 0, int? min, int? max})
    : super(key: key, defaultValue: defaultValue, min: min, max: max, codec: _codec);

  /// The same preference as [PreferenceInt.new], kept encrypted with a key of
  /// its own, so that it stays unreadable even to whoever can open the
  /// database. On the web it is kept in plain text, like the
  /// rest of the database.
  PreferenceInt.encrypted({required String key, int defaultValue = 0, int? min, int? max})
    : super.encrypted(key: key, defaultValue: defaultValue, min: min, max: max, codec: _codec);

  /// [value] kept between `min` and `max`.
  ///
  /// Throws a [PreferenceIntPrecisionError] on the web when it is beyond
  /// what a browser keeps exactly.
  @override
  int normalize(int value) => webSafeInt(key: key, value: super.normalize(value), isEncrypted: isEncrypted);
}
