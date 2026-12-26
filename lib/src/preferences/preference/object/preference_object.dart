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

import 'package:fiber_services/src/preferences/codecs/preference_object_codecs.dart';
import 'package:fiber_services/src/preferences/key/preference_key.dart';
import 'package:fiber_services/src/preferences/preference/preference.dart';

/// A model of the app kept between two launches, as the JSON its
/// `toJson()` gives, and read back by its `fromJson`, such as the filters
/// of a list.
///
/// Use it for a value the typed preferences do not cover. The model writes
/// its own JSON, with `@Json()` of `fiber_json`: the build finds the
/// preference and registers the `fromJson(Object? json)` and the
/// `toJson()` of the model, so the preference names neither, and it stops
/// with the declaration to write when the model has none. A value that
/// cannot be read back, such as one written by an older version of the app
/// whose fields changed since, reads [defaultValue] rather than throwing.
/// Two values that give the same JSON count as the same value, even when
/// their type has no `==`.
///
/// ```dart
/// @Json()
/// final class Cost {
///   final int minorUnits;
///   final String currencyCode;
///
///   const Cost({required this.minorUnits, required this.currencyCode});
///
///   factory Cost.fromJson(Object? json) => _$CostFromJson(json);
///
///   Map<String, Object?> toJson() => _$CostToJson(this);
/// }
///
/// final PreferenceObject<Cost> _budget = PreferenceObject(
///   key: 'budget',
///   defaultValue: const Cost(minorUnits: 5000, currencyCode: 'EUR'),
/// );
/// ```
///
/// The build finds it as a top-level variable or a field of a class, not as
/// a local variable. Reading or writing it before
/// `FiberServices.initialize()`, which registers the model, throws a
/// `PreferenceCodecMissingError`.
final class PreferenceObject<T extends Object> extends Preference<T> {
  /// The value kept under [key], [defaultValue] while nothing is, turned into
  /// JSON and read back by the model [T].
  PreferenceObject({required String key, required T defaultValue})
    : super(
        key: key,
        defaultValue: defaultValue,
        codec: RegisteredObjectCodec<T>(PreferenceKey(key)),
      );

  /// The same preference as [PreferenceObject.new], kept encrypted with a key
  /// of its own, so that it stays unreadable even to whoever can open the
  /// database. On the web it is kept in plain text, like the
  /// rest of the database.
  PreferenceObject.encrypted({required String key, required T defaultValue})
    : super.encrypted(
        key: key,
        defaultValue: defaultValue,
        codec: RegisteredObjectCodec<T>(PreferenceKey(key)),
      );
}
