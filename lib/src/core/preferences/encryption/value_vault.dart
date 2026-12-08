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

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/preferences/encryption/opened_values.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_cipher.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:meta/meta.dart';

/// The key that encrypts the values of the encrypted preferences, made on
/// the first write and kept in the key store of the system.
///
/// It is apart from the key of the database, so that a value stays
/// unreadable to whoever opens the database.
@internal
final class ValueVault {
  /// The name of the key in the key store.
  static const KeyName keyName = KeyName('preferences.value_key');

  /// The waits between two reads of the key, when the key store throws or
  /// has no key while encrypted values are kept: a key store busy for a
  /// moment, such as the Android Keystore right after a boot, gives the key
  /// at the next read.
  static const List<Duration> retryDelays = [
    Duration(milliseconds: 100),
    Duration(milliseconds: 400),
  ];
  final DatabaseKeyStore? _keys;
  final List<Duration> _retryDelays;
  ValueCipher? _cipher;

  /// The vault of the key kept in [keys], or, when [keys] is `null`, as on
  /// the web, a vault that encrypts nothing.
  ///
  /// [delays] replaces [retryDelays], for a test that does not wait.
  ValueVault(DatabaseKeyStore? keys, {List<Duration> delays = retryDelays})
    : _keys = keys,
      _retryDelays = delays;

  /// Whether the encrypted preferences are kept encrypted. On the web they
  /// are not: the key would sit in the same browser as the values.
  bool get encrypts => _keys != null;

  /// The cipher of the key kept, made from a new key when there is none;
  /// `null` for a vault that encrypts nothing.
  ///
  /// A new key is only made here, for a write, never while the values
  /// load: a key store that had no key for a moment keeps the old one,
  /// and the values it encrypted read again at the next launch.
  ///
  /// Throws what the key store throws when it refuses the key.
  Future<ValueCipher?> cipher() async {
    final keys = _keys;
    if (_cipher != null || keys == null) return _cipher;
    final kept = await keys.read();
    return _cipher = kept == null ? await _newCipher(keys) : ValueCipher(kept);
  }

  /// [rows], the text of each key of the storage, with the encrypted ones
  /// decrypted.
  ///
  /// Each row that cannot be read gives a `PreferenceEncryptionIssue`, and
  /// is kept as it is: nothing is deleted here.
  Future<OpenedValues> open(Map<String, String> rows) async {
    final keys = _keys;
    if (keys == null || !rows.values.any(ValueCipher.isEncrypted)) {
      return OpenedValues.plain(rows);
    }
    final sorted = _SortedRows(rows);
    final read = await _readKey(keys);
    final kept = read.key;
    if (kept != null) return sorted.decryptedWith(_cipher = ValueCipher(kept));
    final cause = read.error;
    if (cause != null) {
      return OpenedValues.keyUnavailable(
        plain: sorted.plain,
        keys: sorted.encrypted.keys.toSet(),
        cause: cause,
      );
    }
    return OpenedValues.keyLost(
      plain: sorted.plain,
      keys: sorted.encrypted.keys.toSet(),
    );
  }

  /// The key kept in [keys], read again after each of [_retryDelays] while
  /// the key store throws or has none.
  Future<_KeyRead> _readKey(DatabaseKeyStore keys) async {
    var read = await _KeyRead.from(keys);
    for (final delay in _retryDelays) {
      if (read.key != null) return read;
      await Future<void>.delayed(delay);
      read = await _KeyRead.from(keys);
    }
    return read;
  }

  static Future<ValueCipher> _newCipher(DatabaseKeyStore keys) async {
    final key = DatabaseKey.generate();
    await keys.write(key);
    return ValueCipher(key);
  }
}

/// What one read of the key store gave: the [key], none, or the [error] it
/// threw.
final class _KeyRead {
  /// The key kept, `null` when there is none or the read threw.
  final DatabaseKey? key;

  /// What the key store threw, `null` when it answered.
  final Object? error;

  const _KeyRead({this.key, this.error});

  /// One read of [keys].
  static Future<_KeyRead> from(DatabaseKeyStore keys) async {
    try {
      return _KeyRead(key: await keys.read());
    } on Object catch (error) {
      return _KeyRead(error: error);
    }
  }
}

/// The rows of the storage, sorted by whether a [ValueCipher] wrote them.
final class _SortedRows {
  /// The rows that hold JSON text.
  final Map<String, String> plain = {};

  /// The rows that hold encrypted text.
  final Map<String, String> encrypted = {};

  _SortedRows(Map<String, String> rows) {
    for (final row in rows.entries) {
      final side = ValueCipher.isEncrypted(row.value) ? encrypted : plain;
      side[row.key] = row.value;
    }
  }

  /// The [plain] rows with each [encrypted] row that [cipher] decrypts,
  /// the others rejected and kept.
  OpenedValues decryptedWith(ValueCipher cipher) {
    final json = {...plain};
    final decrypted = <String>{};
    final rejected = <String>{};
    for (final row in encrypted.entries) {
      final text = cipher.decrypt(
        key: PreferenceKey(row.key),
        stored: row.value,
      );
      if (text == null) {
        rejected.add(row.key);
      } else {
        json[row.key] = text;
        decrypted.add(row.key);
      }
    }
    return OpenedValues.decrypted(
      json: json,
      encrypted: decrypted,
      rejected: rejected,
    );
  }
}
