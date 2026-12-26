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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/preferences/codecs/preference_object_codecs.dart';

/// A [PreferenceObject] of a test, whose [toJson] and [fromJson] it
/// registers first, as the generated `FiberServices.initialize()` does for
/// the models of an app.
PreferenceObject<T> objectPreference<T extends Object>({
  required String key,
  required T defaultValue,
  required PreferenceToJson<T> toJson,
  required PreferenceFromJson<T> fromJson,
}) {
  registerPreferenceObjectCodec<T>(toJson: toJson, fromJson: fromJson);
  return PreferenceObject<T>(key: key, defaultValue: defaultValue);
}

/// An encrypted [PreferenceObject] of a test, whose [toJson] and
/// [fromJson] it registers first.
PreferenceObject<T> encryptedObjectPreference<T extends Object>({
  required String key,
  required T defaultValue,
  required PreferenceToJson<T> toJson,
  required PreferenceFromJson<T> fromJson,
}) {
  registerPreferenceObjectCodec<T>(toJson: toJson, fromJson: fromJson);
  return PreferenceObject<T>.encrypted(key: key, defaultValue: defaultValue);
}

/// A [PreferenceObjectOrNull] of a test, whose [toJson] and [fromJson] it
/// registers first.
PreferenceObjectOrNull<T> objectPreferenceOrNull<T extends Object>({
  required String key,
  required PreferenceToJson<T> toJson,
  required PreferenceFromJson<T> fromJson,
}) {
  registerPreferenceObjectCodec<T>(toJson: toJson, fromJson: fromJson);
  return PreferenceObjectOrNull<T>(key: key);
}

/// An encrypted [PreferenceObjectOrNull] of a test, whose [toJson] and
/// [fromJson] it registers first.
PreferenceObjectOrNull<T> encryptedObjectPreferenceOrNull<T extends Object>({
  required String key,
  required PreferenceToJson<T> toJson,
  required PreferenceFromJson<T> fromJson,
}) {
  registerPreferenceObjectCodec<T>(toJson: toJson, fromJson: fromJson);
  return PreferenceObjectOrNull<T>.encrypted(key: key);
}
