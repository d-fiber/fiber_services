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
import 'package:fiber_services/src/preferences/codecs/preference_json.dart';
import 'package:fiber_services/src/preferences/preference/preference.dart';

/// A value of a type of the app kept between two launches, as the JSON its
/// `toJson` gives, and read back by its `fromJson`, such as the filters of
/// a list.
///
/// Use it for a value the typed preferences do not cover. A value that
/// cannot be read back, such as one written by an older version of the app
/// whose fields changed since, reads [defaultValue] rather than throwing.
/// Two values that give the same JSON count as the same value, even when
/// their type has no `==`.
///
/// ```dart
/// final PreferenceObject<JobFilters> _filters = PreferenceObject(
///   key: 'job_filters',
///   defaultValue: JobFilters.none,
///   toJson: (value) => value.toJson(),
///   fromJson: (json) => JobFilters.fromJson(json as Map<String, Object?>),
/// );
/// ```
final class PreferenceObject<T extends Object> extends Preference<T> {
  /// The value kept under [key], [defaultValue] while nothing is, turned
  /// into JSON by [toJson] and read back by [fromJson], which throws when
  /// the JSON holds no [T], and kept encrypted when [isEncrypted] is `true`.
  PreferenceObject({
    required String key,
    required T defaultValue,
    required PreferenceToJson<T> toJson,
    required PreferenceFromJson<T> fromJson,
    bool isEncrypted = false,
  }) : super(
         key: key,
         defaultValue: defaultValue,
         codec: ObjectPreferenceCodec(toJson: toJson, fromJson: fromJson),
         isEncrypted: isEncrypted,
       );
}
