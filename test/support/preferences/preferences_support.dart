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

import 'package:fiber_services/src/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_at_key.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_selection.dart';
import 'package:fiber_services/src/preferences/store/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';

Future<PreferencesStorage> loadPreferences([PreferencesStorage? storage]) async {
  final used = storage ?? MemoryPreferencesStorage();
  await PreferencesStore.load(storage: () async => used, vault: ValueVault(keys: null));
  addTearDown(PreferencesStore.unload);
  return used;
}

final class FailingPreferencesStorage implements PreferencesStorage {
  final Map<String, String> values;

  FailingPreferencesStorage([this.values = const {}]);

  @override
  StoredJsonSelection get all => _FailingSelection(values);

  @override
  StoredJsonAtKey key(String key) => _FailingAtKey(values[key]);

  @override
  Future<void> dispose() async {}
}

final class _FailingSelection implements StoredJsonSelection {
  final Map<String, String> _values;

  const _FailingSelection(this._values);

  @override
  Future<Map<String, String>> get() async => Map.of(_values);

  @override
  Future<void> delete() async => throw StateError('The database is full.');
}

final class _FailingAtKey implements StoredJsonAtKey {
  final String? _json;

  const _FailingAtKey(this._json);

  @override
  Future<String?> get() async => _json;

  @override
  Future<void> save(String json) async => throw StateError('The database is full.');

  @override
  Future<void> delete() async => throw StateError('The database is full.');
}
