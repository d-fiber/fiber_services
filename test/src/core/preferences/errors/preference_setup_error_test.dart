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
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('before the preferences are loaded', () {
    test('reading a preference throws a typed error', () {
      // Arrange
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');

      // Act
      bool read() => accepted.value;

      // Assert
      expect(read, throwsA(isA<PreferencesNotInitializedError>()));
    });

    test('the error names FiberServices.initialize()', () {
      // Arrange
      final error = PreferencesNotInitializedError();

      // Act
      final message = error.toString();

      // Assert
      expect(message, contains('FiberServices.initialize()'));
    });
  });

  group('a value that is not JSON', () {
    test('is shown in the message of a plain preference', () {
      // Arrange
      final error = PreferenceNotEncodableError(
        key: const PreferenceKey('filters'),
        value: 'Paris',
        isEncrypted: false,
        unsupportedType: DateTime,
      );

      // Act
      final message = error.toString();

      // Assert
      expect(message, contains('Paris'));
      expect(message, contains('filters'));
      expect(message, contains('DateTime'));
    });

    test('is left out of the message of an encrypted preference, which '
        'names its key and its type only', () {
      // Arrange
      final error = PreferenceNotEncodableError(
        key: const PreferenceKey('session'),
        value: 'token-4242',
        isEncrypted: true,
        unsupportedType: null,
      );

      // Act
      final message = error.toString();

      // Assert
      expect(message, isNot(contains('token-4242')));
      expect(message, contains('session'));
      expect(message, contains('String'));
      expect(error.valueType, String);
    });
  });

  group('the name of each error', () {
    test('is the name of its class, kept through minification', () {
      // Arrange
      final errors = <PreferenceSetupError>[
        PreferencesNotInitializedError(),
        PreferenceInvalidKeyError(' '),
        PreferenceKeyConflictError(
          key: const PreferenceKey('theme'),
          first: int,
          second: String,
        ),
        PreferenceEncryptionConflictError(const PreferenceKey('theme')),
        PreferenceInvalidBoundsError(
          key: const PreferenceKey('count'),
          min: 9,
          max: 1,
          defaultValue: 0,
        ),
      ];

      // Act
      final names = [for (final error in errors) error.name];

      // Assert
      expect(names, [
        'PreferencesNotInitializedError',
        'PreferenceInvalidKeyError',
        'PreferenceKeyConflictError',
        'PreferenceEncryptionConflictError',
        'PreferenceInvalidBoundsError',
      ]);
    });
  });
}
