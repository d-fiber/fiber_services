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

import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/preferences/preferences_support.dart';

void main() {
  group('the nullable variant', () {
    test('reads null while nothing is kept', () async {
      // Arrange
      await loadPreferences();
      final originalUrl = PreferenceStringOrNull(key: 'original_url');

      // Act
      final value = originalUrl.value;

      // Assert
      expect(value, isNull);
      expect(originalUrl.isNull, isTrue);
      expect(originalUrl.hasValue, isFalse);
    });

    test('set of null removes the key and reads null again', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final originalUrl = PreferenceStringOrNull(key: 'original_url');
      await originalUrl.set('/jobs/42');

      // Act
      final removed = await originalUrl.set(null);

      // Assert
      expect(removed, isTrue);
      expect(originalUrl.value, isNull);
      expect(storage.values, isEmpty);
    });

    test('hasValue tells a kept value, even an empty one', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'original_url': '""'}));
      final originalUrl = PreferenceStringOrNull(key: 'original_url');

      // Act
      final hasValue = originalUrl.hasValue;

      // Assert
      expect(hasValue, isTrue);
      expect(originalUrl.isNull, isFalse);
    });
  });
}
