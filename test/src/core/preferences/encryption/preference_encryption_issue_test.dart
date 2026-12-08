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

import 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('an encryption issue', () {
    test('names the keys concerned and the class it is', () {
      // Arrange
      const issue = PreferenceValueKeyLost({
        PreferenceKey('token'),
        PreferenceKey('pin'),
      });

      // Act
      final text = issue.toString();

      // Assert
      expect(issue.name, 'PreferenceValueKeyLost');
      expect(text, startsWith('PreferenceValueKeyLost: '));
      expect(text, contains('token, pin'));
    });

    test('names the type of what the key store threw, never its text', () {
      // Arrange
      final issue = PreferenceValueKeyUnavailable(
        keys: const {PreferenceKey('token')},
        cause: StateError('secret detail'),
      );

      // Act
      final message = issue.message;

      // Assert
      expect(message, contains('StateError'));
      expect(message, isNot(contains('secret detail')));
    });

    test('names a rejected value by its key', () {
      // Arrange
      const issue = PreferenceValueRejected(PreferenceKey('pin'));

      // Act
      final message = issue.message;

      // Assert
      expect(issue.name, 'PreferenceValueRejected');
      expect(message, contains('"pin"'));
    });
  });
}
