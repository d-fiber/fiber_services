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

import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_at_key.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_selection.dart';

/// A [PreferencesStorage] kept in memory, for a test that reads and writes
/// preferences without a database.
///
/// [dispose] keeps the values, so that a test gives the same storage to a
/// second `Preferences.initialize()` to check what survives a restart:
///
/// ```dart
/// final storage = MemoryPreferencesStorage();
/// await Preferences.initialize(storage: storage);
/// await launchCount.update((count) => count + 1);
/// await Preferences.dispose();
/// storage.values; // {launch_count: 1}
/// ```
final class MemoryPreferencesStorage implements PreferencesStorage {
  final Map<String, String> _values;

  /// A storage that starts with [values], the JSON text under each key.
  MemoryPreferencesStorage([Map<String, String> values = const {}]) : _values = Map.of(values);

  /// The JSON text kept under each key now.
  Map<String, String> get values => Map.unmodifiable(_values);

  @override
  StoredJsonSelection get all => _MemoryJsonSelection(_values);

  @override
  StoredJsonAtKey key(String key) => _MemoryJsonAtKey(values: _values, key: key);

  @override
  Future<void> dispose() async {}
}

/// Every text of a [MemoryPreferencesStorage].
final class _MemoryJsonSelection implements StoredJsonSelection {
  final Map<String, String> _values;

  const _MemoryJsonSelection(this._values);

  @override
  Future<Map<String, String>> get() async => Map.of(_values);

  @override
  Future<void> delete() async => _values.clear();
}

/// The text of one key of a [MemoryPreferencesStorage].
final class _MemoryJsonAtKey implements StoredJsonAtKey {
  final Map<String, String> _values;
  final String _key;

  const _MemoryJsonAtKey({required Map<String, String> values, required String key}) : _values = values, _key = key;

  @override
  Future<String?> get() async => _values[_key];

  @override
  Future<void> save(String json) async => _values[_key] = json;

  @override
  Future<void> delete() async => _values.remove(_key);
}
