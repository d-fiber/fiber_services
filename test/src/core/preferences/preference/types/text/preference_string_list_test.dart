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

import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list_or_null.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../../support/preferences/preferences_support.dart';

void main() {
  group('PreferenceStringList', () {
    test('update keeps a new list', () async {
      // Arrange
      await loadPreferences();
      final pinned = PreferenceStringList(key: 'pinned_jobs');

      // Act
      await pinned.update((ids) => [...ids, 'a']);
      await pinned.update((ids) => [...ids, 'b']);
      await pinned.update((ids) => ids.where((id) => id != 'a').toList());

      // Assert
      expect(pinned.value, ['b']);
    });

    test('gives an unmodifiable list', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'pinned_jobs': '["a"]'}));
      final pinned = PreferenceStringList(key: 'pinned_jobs');

      // Act
      void change() => pinned.value.add('b');

      // Assert
      expect(change, throwsUnsupportedError);
    });

    test('compares lists by their items', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'pinned_jobs': '["a"]'}));
      final pinned = PreferenceStringList(key: 'pinned_jobs');
      final emitted = <List<String>>[];
      pinned.stream.listen(emitted.add);
      await pumpEventQueue();

      // Act
      await pinned.set(['a']);
      await pumpEventQueue();

      // Assert
      expect(emitted, [
        ['a'],
      ]);
    });

    test('an update that keeps the same items writes nothing', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final pinned = PreferenceStringList(key: 'pinned_jobs');

      // Act
      final kept = await pinned.update((ids) => [...ids]);

      // Assert
      expect(kept, isTrue);
      expect(storage.values, isEmpty);
    });

    test('nullable gives an unmodifiable list once set', () async {
      // Arrange
      await loadPreferences();
      final interests = PreferenceStringListOrNull(key: 'interests');
      await interests.set(['plumbing']);

      // Act
      void change() => interests.value!.add('heating');

      // Assert
      expect(change, throwsUnsupportedError);
    });
  });
}
