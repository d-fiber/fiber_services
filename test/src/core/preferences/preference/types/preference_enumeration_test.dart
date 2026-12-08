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
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration_or_null.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../support/preferences/preferences_support.dart';

enum _Theme { system, light, dark }

void main() {
  group('PreferenceEnumeration', () {
    test('keeps a value by its name', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final theme = PreferenceEnumeration(
        key: 'theme',
        defaultValue: _Theme.system,
        values: _Theme.values,
      );

      // Act
      await theme.set(_Theme.dark);

      // Assert
      expect(storage.values, {'theme': '"dark"'});
      expect(theme.value, _Theme.dark);
    });

    test('refuses a default value missing from its values', () {
      // Act
      PreferenceEnumeration<_Theme> declare() => PreferenceEnumeration(
        key: 'theme',
        defaultValue: _Theme.dark,
        values: const [_Theme.system, _Theme.light],
      );

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidValuesError>()));
    });

    test('nullable refuses an empty list of values', () {
      // Act
      PreferenceEnumerationOrNull<_Theme> declare() =>
          PreferenceEnumerationOrNull(key: 'theme', values: const []);

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidValuesError>()));
    });

    test('reads a name no value has anymore as the default value', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'theme': '"sepia"'}));
      final theme = PreferenceEnumeration(
        key: 'theme',
        defaultValue: _Theme.light,
        values: _Theme.values,
      );

      // Act
      final value = theme.value;

      // Assert
      expect(value, _Theme.light);
    });

    test('nullable reads null until a value is kept', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'theme': '"dark"'}));
      final theme = PreferenceEnumerationOrNull(
        key: 'theme',
        values: _Theme.values,
      );

      // Act
      final value = theme.value;

      // Assert
      expect(value, _Theme.dark);
    });
  });
}
