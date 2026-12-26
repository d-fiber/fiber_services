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
import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/key/preference_key.dart';
import 'package:fiber_services/src/preferences/preference/numbers/bounds.dart';
import 'package:fiber_services/src/preferences/preference/preference.dart';
import 'package:meta/meta.dart';

/// A number kept between two launches, between its `min` and its `max`
/// when they are given: a value set or read out of them becomes the
/// nearest bound, so that `update((count) => count + 1)` stops at the
/// `max`.
///
/// It is what `PreferenceInt` and `PreferenceDouble` share. An app
/// declares one of them, and does not name this class.
abstract base class PreferenceNumber<T extends num> extends Preference<T> {
  final Bounds<T> _bounds;

  /// The number kept under [key], [defaultValue] while nothing is, kept between
  /// [min] and [max], turned into JSON by [codec].
  ///
  /// Throws a [PreferenceInvalidBoundsError] when a bound is not a number,
  /// [min] is greater than [max], or [defaultValue] is out of them.
  PreferenceNumber({
    required String key,
    required T defaultValue,
    required T? min,
    required T? max,
    required PreferenceCodec<T> codec,
  }) : this._(
         key: key,
         defaultValue: defaultValue,
         bounds: Bounds(min: min, max: max),
         codec: codec,
       );

  /// The same preference as [PreferenceNumber.new], kept encrypted with a key
  /// of its own, so that it stays unreadable even to whoever can open the
  /// database. On the web it is kept in plain text, like the
  /// rest of the database.
  PreferenceNumber.encrypted({
    required String key,
    required T defaultValue,
    required T? min,
    required T? max,
    required PreferenceCodec<T> codec,
  }) : this._encrypted(
         key: key,
         defaultValue: defaultValue,
         bounds: Bounds(min: min, max: max),
         codec: codec,
       );

  PreferenceNumber._({
    required String key,
    required T defaultValue,
    required Bounds<T> bounds,
    required PreferenceCodec<T> codec,
  }) : _bounds = bounds,
       super(
         key: key,
         defaultValue: _checkedDefault(key: key, defaultValue: defaultValue, bounds: bounds),
         codec: codec,
       );

  PreferenceNumber._encrypted({
    required String key,
    required T defaultValue,
    required Bounds<T> bounds,
    required PreferenceCodec<T> codec,
  }) : _bounds = bounds,
       super.encrypted(
         key: key,
         defaultValue: _checkedDefault(key: key, defaultValue: defaultValue, bounds: bounds),
         codec: codec,
       );

  /// Whether at least one of the bounds is given.
  @protected
  bool get isBounded => _bounds.isBounded;

  @override
  T normalize(T value) => _bounds.clamp(value);

  /// [defaultValue], once checked against [bounds].
  static T _checkedDefault<T extends num>({required String key, required T defaultValue, required Bounds<T> bounds}) {
    if (!bounds.isValid || !bounds.contains(defaultValue)) {
      throw PreferenceInvalidBoundsError(
        key: PreferenceKey(key),
        min: bounds.min,
        max: bounds.max,
        defaultValue: defaultValue,
      );
    }
    return defaultValue;
  }
}
