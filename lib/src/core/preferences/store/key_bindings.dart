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

import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/keyed_preference.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:meta/meta.dart';

/// The first preference read with each key, which every later preference
/// of the same key must match in type and in encryption.
///
/// Otherwise one preference would read what another one wrote, or keep in
/// plain text what another one encrypts.
@internal
final class KeyBindings {
  final Map<PreferenceKey, _Binding> _firsts = {};

  /// Records [preference] under its key, and returns whether it is the
  /// first preference read with that key.
  ///
  /// Throws a [PreferenceKeyConflictError] when a preference of another
  /// type was read with the same key, and a
  /// [PreferenceEncryptionConflictError] when one of them is encrypted and
  /// the other is not.
  bool add(KeyedPreference preference) {
    final key = preference.key;
    final first = _firsts[key];
    if (first == null) {
      _firsts[key] = _Binding(preference);
      return true;
    }
    first.check(preference);
    return false;
  }

  /// Whether the preferences of [key] keep it encrypted, `false` while no
  /// preference of [key] was read.
  bool isEncrypted(PreferenceKey key) => _firsts[key]?.isEncrypted ?? false;
}

/// The type of the first preference read with a key, and whether it keeps
/// its value encrypted.
final class _Binding {
  final Type type;
  final bool isEncrypted;

  _Binding(KeyedPreference preference)
    : type = preference.runtimeType,
      isEncrypted = preference.isEncrypted;

  /// Throws when [other], read with the same key, does not match this one.
  void check(KeyedPreference other) {
    if (other.runtimeType != type) {
      throw PreferenceKeyConflictError(
        key: other.key,
        first: type,
        second: other.runtimeType,
      );
    }
    if (other.isEncrypted != isEncrypted) {
      throw PreferenceEncryptionConflictError(other.key);
    }
  }
}
