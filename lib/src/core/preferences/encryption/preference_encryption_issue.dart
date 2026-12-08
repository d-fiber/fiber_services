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

import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';

/// Something that kept the value of an encrypted preference from being
/// read, found while `Preferences.initialize()` loaded the preferences.
///
/// None of them throws, and none of them deletes a value: each preference
/// concerned reads its default value, its encrypted value kept aside until
/// a `set` replaces it, or a `reset` or `Preferences.store.clear()` deletes
/// it. The issue is listed in `Preferences.store.issues`, which
/// `FiberServices.initialize()` writes to the logs. An issue names the keys
/// of the preferences, never their values, so it is safe to log.
///
/// ```dart
/// for (final issue in Preferences.store.issues) {
///   Logan.warning(issue.message);
/// }
/// ```
sealed class PreferenceEncryptionIssue {
  /// An issue found while the preferences loaded.
  const PreferenceEncryptionIssue();

  /// The name of the issue, as its class is named, readable in a release
  /// build too.
  String get name;

  /// What happened, and what became of the values.
  String get message;

  @override
  String toString() => '$name: $message';
}

/// The key that encrypts the values was not in the key store anymore, after
/// three reads, most often after the app was restored on another device or
/// its data was erased from the key store.
///
/// The values of [keys] read their default value, and are kept aside, as
/// they are: if the key comes back, as with a key store that had lost it
/// for a moment, they read again at the next launch. The first write of an
/// encrypted preference makes a new key; from then on each old value is
/// dropped one at a time, when its preference is set or reset.
///
/// ```dart
/// final lost = Preferences.store.issues.whereType<PreferenceValueKeyLost>();
/// if (lost.any((issue) => issue.keys.contains(AppPreferences.token.key))) {
///   showSignIn();
/// }
/// ```
final class PreferenceValueKeyLost extends PreferenceEncryptionIssue {
  /// The keys of the preferences whose values are kept aside, unread.
  final Set<PreferenceKey> keys;

  /// The issue of the values of [keys], kept aside without their key.
  const PreferenceValueKeyLost(this.keys);

  @override
  String get name => 'PreferenceValueKeyLost';

  @override
  String get message =>
      'The key that encrypts the preferences was lost: the values of '
      '${keys.join(', ')} read their default value, and are kept aside '
      'until each one is set or reset.';
}

/// The key store refused to give the key that encrypts the values, three
/// times in half a second, such as a Linux desktop without a keyring
/// running.
///
/// The values of [keys] stay as they are, so a later launch that reads the
/// key reads them again. Until then they read their default value, and a
/// write of an encrypted preference returns `false`.
final class PreferenceValueKeyUnavailable extends PreferenceEncryptionIssue {
  /// The keys of the preferences left unread.
  final Set<PreferenceKey> keys;

  /// What the key store threw.
  final Object cause;

  /// The issue of the values of [keys], left unread because the key store
  /// threw [cause].
  const PreferenceValueKeyUnavailable({
    required this.keys,
    required this.cause,
  });

  @override
  String get name => 'PreferenceValueKeyUnavailable';

  @override
  String get message =>
      'The key store refused the key that encrypts the preferences '
      '(${cause.runtimeType}): the values of ${keys.join(', ')} were kept, '
      'and read their default value until it gives the key.';
}

/// The encrypted value of [key] was refused: it was changed since it was
/// written, moved from another key, or written with a key lost since.
///
/// The preference reads its default value, and the value is kept aside
/// until a `set` replaces it, or a `reset` deletes it.
final class PreferenceValueRejected extends PreferenceEncryptionIssue {
  /// The key of the preference whose value is kept aside, unread.
  final PreferenceKey key;

  /// The issue of the value kept under [key].
  const PreferenceValueRejected(this.key);

  @override
  String get name => 'PreferenceValueRejected';

  @override
  String get message =>
      'The encrypted value of "$key" failed its authentication: it reads '
      'its default value, and is kept aside until it is set or reset.';
}
