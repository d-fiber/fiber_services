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

import 'dart:convert';

import 'package:fiber_services/src/core/preferences/encryption/opened_values.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:meta/meta.dart';

/// The value of every key saved, held in memory so that a preference is
/// read without waiting.
///
/// A text that is not JSON is left out, so its preference reads its
/// default value, but its row is remembered, so that a reset or a clear
/// still deletes it.
@internal
final class LoadedValues {
  final Map<PreferenceKey, Object> _json;

  /// The keys whose value the storage keeps encrypted.
  final Set<PreferenceKey> _encrypted;

  /// The keys whose row the storage keeps but that could not be read: a
  /// text that is not JSON, the JSON `null`, or an encrypted text that
  /// could not be decrypted.
  final Set<PreferenceKey> _unread;

  /// The values of [opened], decoded.
  factory LoadedValues(OpenedValues opened) {
    final json = <PreferenceKey, Object>{};
    final unread = <PreferenceKey>{
      for (final key in opened.unread) PreferenceKey(key),
    };
    for (final row in opened.json.entries) {
      final decoded = _decode(row.value);
      if (decoded == null) {
        unread.add(PreferenceKey(row.key));
      } else {
        json[PreferenceKey(row.key)] = decoded;
      }
    }
    return LoadedValues._(
      json: json,
      encrypted: {for (final key in opened.encrypted) PreferenceKey(key)},
      unread: unread,
    );
  }

  LoadedValues._({
    required this._json,
    required this._encrypted,
    required this._unread,
  });

  /// The keys kept now.
  Set<PreferenceKey> get keys => Set.unmodifiable(_json.keys);

  /// Whether the storage keeps no row at all, read or not.
  bool get isEmpty => _json.isEmpty && _unread.isEmpty;

  /// Whether a value is kept under [key].
  bool contains(PreferenceKey key) => _json.containsKey(key);

  /// Whether the storage keeps a row under [key], read or not.
  bool hasRow(PreferenceKey key) =>
      _json.containsKey(key) || _unread.contains(key);

  /// The decoded JSON kept under [key], `null` when none is.
  ///
  /// It stays the same object until [key] changes.
  Object? jsonOf(PreferenceKey key) => _json[key];

  /// Whether the storage keeps the value of [key] encrypted.
  bool isStoredEncrypted(PreferenceKey key) => _encrypted.contains(key);

  /// Holds [json], the JSON text the storage now keeps under [key], or
  /// forgets [key] when [json] holds no JSON.
  ///
  /// [decoded], when given, is what decoding [json] gives, which is then
  /// held without decoding [json] again.
  void hold({
    required PreferenceKey key,
    required String json,
    Object? decoded,
  }) {
    _unread.remove(key);
    if (decoded ?? _decode(json) case final value?) {
      _json[key] = value;
    } else {
      _json.remove(key);
    }
  }

  /// Forgets the value of [key], which the storage deleted.
  void forget(PreferenceKey key) {
    _json.remove(key);
    _encrypted.remove(key);
    _unread.remove(key);
  }

  /// Forgets every value, which the storage cleared.
  void forgetAll() {
    _json.clear();
    _encrypted.clear();
    _unread.clear();
  }

  /// Records that the storage keeps the value of [key] encrypted.
  void markEncrypted(PreferenceKey key) => _encrypted.add(key);

  /// Records that the storage keeps the value of [key] as plain JSON.
  void markPlain(PreferenceKey key) => _encrypted.remove(key);

  /// The value of [json], `null` when it is not JSON or is JSON `null`.
  static Object? _decode(String json) {
    try {
      return jsonDecode(json) as Object?;
    } on FormatException {
      return null;
    }
  }
}
