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

import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../../support/preferences/preferences_support.dart';

void main() {
  group('PreferenceInt', () {
    test('update adds and takes away from the value', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'launch_count');

      // Act
      await count.update((value) => value + 1);
      await count.update((value) => value + 3);
      await count.update((value) => value - 1);

      // Assert
      expect(count.value, 3);
    });

    test('keeps a value set between min and max', () async {
      // Arrange
      await loadPreferences();
      final quantity = PreferenceInt(
        key: 'quantity',
        defaultValue: 1,
        min: 1,
        max: 9,
      );

      // Act
      await quantity.set(42);

      // Assert
      expect(quantity.value, 9);
    });

    test('reads a value kept out of its bounds as the nearest bound', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'quantity': '-4'}));
      final quantity = PreferenceInt(
        key: 'quantity',
        defaultValue: 1,
        min: 1,
        max: 9,
      );

      // Act
      final value = quantity.value;

      // Assert
      expect(value, 1);
    });

    test('update stops at max', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final quantity = PreferenceInt(key: 'quantity', defaultValue: 8, max: 9);

      // Act
      await quantity.update((value) => value + 1);
      await quantity.update((value) => value + 1);

      // Assert
      expect(quantity.value, 9);
      expect(storage.values, {'quantity': '9'});
    });
  });
}
