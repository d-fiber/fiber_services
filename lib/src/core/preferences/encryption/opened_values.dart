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

import 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:meta/meta.dart';

/// The rows of the storage once `ValueVault.open` decrypted those it could.
@internal
final class OpenedValues {
  /// The JSON text of each key that could be read, decrypted.
  final Map<String, String> json;

  /// The keys of [json] that the storage keeps encrypted.
  final Set<String> encrypted;

  /// The keys whose rows are kept but could not be read: the key store
  /// refused the key or had none, or the row failed its authentication.
  /// Each one reads its default value until a write replaces it, and a
  /// reset or a clear still deletes it.
  final Set<String> unread;

  /// What kept encrypted values from being read.
  final List<PreferenceEncryptionIssue> issues;

  /// The [rows] as they are, none of them encrypted, or read by a vault
  /// that encrypts nothing.
  const OpenedValues.plain(Map<String, String> rows)
    : this._(
        json: rows,
        encrypted: const {},
        unread: const {},
        issues: const [],
      );

  /// The [plain] rows, the encrypted rows of [keys] left unread and kept
  /// because the key store has no key to decrypt them.
  OpenedValues.keyLost({
    required Map<String, String> plain,
    required Set<String> keys,
  }) : this._(
         json: plain,
         encrypted: const {},
         unread: keys,
         issues: [PreferenceValueKeyLost(_typed(keys))],
       );

  /// The [plain] rows, the encrypted rows of [keys] left unread and kept
  /// because the key store threw [cause].
  OpenedValues.keyUnavailable({
    required Map<String, String> plain,
    required Set<String> keys,
    required Object cause,
  }) : this._(
         json: plain,
         encrypted: const {},
         unread: keys,
         issues: [
           PreferenceValueKeyUnavailable(keys: _typed(keys), cause: cause),
         ],
       );

  /// The [json] of every row read, of which [encrypted] were decrypted,
  /// and the [rejected] rows, left unread and kept because they failed
  /// their authentication.
  OpenedValues.decrypted({
    required Map<String, String> json,
    required Set<String> encrypted,
    required Set<String> rejected,
  }) : this._(
         json: json,
         encrypted: encrypted,
         unread: rejected,
         issues: [
           for (final key in rejected)
             PreferenceValueRejected(PreferenceKey(key)),
         ],
       );

  const OpenedValues._({
    required this.json,
    required this.encrypted,
    required this.unread,
    required this.issues,
  });

  static Set<PreferenceKey> _typed(Set<String> keys) => {
    for (final key in keys) PreferenceKey(key),
  };
}
