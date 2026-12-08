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

import 'dart:async';

import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/storage/preferences_storage.dart';

/// A [MemoryPreferencesStorage] whose writes take [delay] and fail while
/// [failWrites] is `true`, and whose reads fail while [failReads] is
/// `true`, for the scenarios that race or break the storage.
final class DelayedPreferencesStorage implements PreferencesStorage {
  final MemoryPreferencesStorage _memory;

  /// How long each write, delete and clear takes.
  Duration delay;

  /// Whether each write, delete and clear throws.
  bool failWrites = false;

  /// Whether reading every row throws.
  bool failReads = false;

  /// How many writes, deletes and clears reached the storage.
  int writeCount = 0;

  /// A storage that starts with [values].
  DelayedPreferencesStorage({
    Map<String, String> values = const {},
    this.delay = Duration.zero,
  }) : _memory = MemoryPreferencesStorage(values);

  /// The JSON text kept under each key now.
  Map<String, String> get values => _memory.values;

  @override
  Future<Map<String, String>> readAll() async {
    if (failReads) {
      throw StateError('The disk is unreadable.');
    }
    return _memory.readAll();
  }

  @override
  Future<void> write({required String key, required String json}) =>
      _change(() => _memory.write(key: key, json: json));

  @override
  Future<void> delete(String key) => _change(() => _memory.delete(key));

  @override
  Future<void> clear() => _change(_memory.clear);

  @override
  Future<void> close() => _memory.close();

  Future<void> _change(Future<void> Function() change) async {
    await Future<void>.delayed(delay);
    if (failWrites) {
      throw StateError('The disk is full.');
    }
    writeCount++;
    await change();
  }
}
