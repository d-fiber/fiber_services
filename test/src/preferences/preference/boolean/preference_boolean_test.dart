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

import 'package:fiber_services/src/preferences/preference/boolean/preference_boolean.dart';
import 'package:fiber_services/src/preferences/preference/boolean/preference_boolean_or_null.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/preferences/preferences_support.dart';

void main() {
  group('PreferenceBoolean', () {
    test('update keeps the opposite of the value', () async {
      // Arrange
      await loadPreferences();
      final isAccepted = PreferenceBoolean(key: 'legal_conditions_accepted');

      // Act
      await isAccepted.update((value) => !value);
      final isAcceptedAfterFirst = isAccepted.value;
      await isAccepted.update((value) => !value);

      // Assert
      expect(isAcceptedAfterFirst, isTrue);
      expect(isAccepted.value, isFalse);
    });

    test('observable() reads the value and cannot be cast back to the preference', () async {
      // Arrange
      await loadPreferences();
      final isAccepted = PreferenceBoolean(key: 'legal_conditions_accepted');
      final isAcceptedReadOnly = isAccepted.observable();

      // Act
      await isAccepted.set(true);

      // Assert
      expect(isAcceptedReadOnly.value, isTrue);
      expect(await isAcceptedReadOnly.stream.first, isTrue);
      expect(isAcceptedReadOnly, isNot(isA<PreferenceBoolean>()));
    });

    test('nullable reads null until it is answered', () async {
      // Arrange
      await loadPreferences();
      final isNotifying = PreferenceBooleanOrNull(key: 'notifications');

      // Act
      final isNotifyingBefore = isNotifying.value;
      await isNotifying.set(true);

      // Assert
      expect(isNotifyingBefore, isNull);
      expect(isNotifying.value, isTrue);
    });
  });
}
