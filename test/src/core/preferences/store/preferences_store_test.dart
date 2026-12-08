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

import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/store/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/preferences/preferences_support.dart';

void main() {
  group('the store', () {
    test('lists the keys kept, those of an older version too', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'old_key': '1'}));
      final name = PreferenceString(key: 'user_name');

      // Act
      await name.set('Ada');

      // Assert
      expect(PreferencesStore.current.keys, {'old_key', 'user_name'});
      expect(
        PreferencesStore.current.contains(const PreferenceKey('user_name')),
        isTrue,
      );
    });

    test('reset gives a preference its default value back', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'user_name': '"Ada"'}));
      final name = PreferenceString(key: 'user_name');

      // Act
      await PreferencesStore.current.reset(name);

      // Assert
      expect(name.value, '');
    });

    test('clear forgets every value and emits the default values', () async {
      // Arrange
      final storage = MemoryPreferencesStorage({
        'user_name': '"Ada"',
        'launch_count': '4',
      });
      await loadPreferences(storage);
      final name = PreferenceString(key: 'user_name');
      final count = PreferenceInt(key: 'launch_count');
      final emitted = <int>[];
      count.stream.listen(emitted.add);
      await pumpEventQueue();

      // Act
      final cleared = await PreferencesStore.current.clear();
      await pumpEventQueue();

      // Assert
      expect(cleared, isTrue);
      expect(name.value, '');
      expect(count.value, 0);
      expect(storage.values, isEmpty);
      expect(emitted, [4, 0]);
    });

    test(
      'clear returns false and keeps the values when the storage fails',
      () async {
        // Arrange
        await loadPreferences(
          FailingPreferencesStorage({'user_name': '"Ada"'}),
        );
        final name = PreferenceString(key: 'user_name');

        // Act
        final cleared = await PreferencesStore.current.clear();

        // Assert
        expect(cleared, isFalse);
        expect(name.value, 'Ada');
      },
    );

    test('load called twice reads the storage once', () async {
      // Arrange
      var opens = 0;
      Future<MemoryPreferencesStorage> open() async {
        opens++;
        return MemoryPreferencesStorage();
      }

      addTearDown(PreferencesStore.unload);

      // Act
      await Future.wait([
        PreferencesStore.load(open: open, vault: ValueVault(null)),
        PreferencesStore.load(open: open, vault: ValueVault(null)),
      ]);

      // Assert
      expect(opens, 1);
      expect(PreferencesStore.isLoaded.value, isTrue);
    });
  });
}
