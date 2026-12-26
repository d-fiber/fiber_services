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
import 'package:fiber_services/src/preferences/codecs/string_list_preference_codec.dart';
import 'package:fiber_services/src/preferences/preference/preference.dart';

/// A list of `String`s kept between two launches, such as the ids of the
/// jobs the user pinned.
///
/// Its value is unmodifiable, and each change keeps a new list, so that a
/// state that compares its fields with `==` sees it. Two lists of the same
/// items in the same order are the same value: setting one equal to the
/// value now keeps and emits nothing.
///
/// ```dart
/// final PreferenceStringList _pinnedJobs = PreferenceStringList(key: 'pinned_jobs');
///
/// await _pinnedJobs.update((ids) => [...ids, 'job-42']);
/// ```
final class PreferenceStringList extends Preference<List<String>> {
  static const PreferenceCodec<List<String>> _codec = StringListPreferenceCodec();

  /// The list kept under [key], [defaultValue] while nothing is.
  PreferenceStringList({required String key, List<String> defaultValue = const []})
    : super(key: key, defaultValue: List<String>.unmodifiable(defaultValue), codec: _codec);

  /// The same preference as [PreferenceStringList.new], kept encrypted with a
  /// key of its own, so that it stays unreadable even to whoever can open the
  /// database. On the web it is kept in plain text, like the
  /// rest of the database.
  PreferenceStringList.encrypted({required String key, List<String> defaultValue = const []})
    : super.encrypted(key: key, defaultValue: List<String>.unmodifiable(defaultValue), codec: _codec);

  @override
  List<String> normalize(List<String> value) => List<String>.unmodifiable(value);
}
