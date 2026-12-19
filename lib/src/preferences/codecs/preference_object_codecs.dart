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

import 'package:fiber_services/src/preferences/codecs/object_preference_codec.dart';
import 'package:fiber_services/src/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/preferences/codecs/preference_json.dart';
import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/preference/preference_key.dart';
import 'package:meta/meta.dart';

/// The `toJson` and the `fromJson` of each type a `PreferenceObject` or a
/// `PreferenceObjectOrNull` keeps, by type.
final Map<Type, ObjectPreferenceCodec<Object>> _codecs = {};

/// Keeps [toJson] and [fromJson], those of the model [T], for the
/// preferences that keep a [T].
///
/// The generated `FiberServices.initialize()` calls it for every model of
/// such a preference the build found, before the preferences load, so
/// that the preference names neither function.
@internal
void registerPreferenceObjectCodec<T extends Object>({
  required PreferenceToJson<T> toJson,
  required PreferenceFromJson<T> fromJson,
}) => _codecs[T] = ObjectPreferenceCodec<Object>(toJson: (value) => toJson(value as T), fromJson: fromJson);

/// The codec of [T], for the preference of [key].
///
/// Throws a [PreferenceCodecMissingError] when none is registered.
ObjectPreferenceCodec<Object> _codecOf<T extends Object>(PreferenceKey key) =>
    _codecs[T] ?? (throw PreferenceCodecMissingError(key: key, type: T));

/// The codec of a `PreferenceObject` or a `PreferenceObjectOrNull`, read
/// from the codecs registered with [registerPreferenceObjectCodec] when the preference is read or written.
@internal
final class RegisteredObjectCodec<T extends Object> implements PreferenceCodec<T> {
  /// The key of the preference, for the error of a missing codec.
  final PreferenceKey key;

  /// The codec of [T] for the preference of [key].
  const RegisteredObjectCodec(this.key);

  @override
  Object? encode(T value) => _codecOf<T>(key).encode(value);

  @override
  T decode(Object json) => _codecOf<T>(key).decode(json) as T;
}
