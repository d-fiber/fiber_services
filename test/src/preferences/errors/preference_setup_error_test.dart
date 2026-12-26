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

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/key/preference_key.dart';
import 'package:fiber_services/src/preferences/preference/boolean/preference_boolean.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('before the preferences are loaded', () {
    test('reading a preference throws a typed error', () {
      // Arrange
      final isAccepted = PreferenceBoolean(key: 'legal_conditions_accepted');

      // Act
      bool read() => isAccepted.value;

      // Assert
      expect(read, throwsA(isA<NotInitializedError>()));
    });

    test('the error names FiberServices.initialize()', () {
      // Arrange
      final isAccepted = PreferenceBoolean(key: 'legal_conditions_accepted');

      // Act
      final message = '${_errorOf(() => isAccepted.value)}';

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
        PreferenceInvalidKeyError(' '),
        PreferenceKeyConflictError(key: const PreferenceKey('theme'), first: int, second: String),
        PreferenceEncryptionConflictError(const PreferenceKey('theme')),
        PreferenceInvalidBoundsError(key: const PreferenceKey('count'), min: 9, max: 1, defaultValue: 0),
      ];

      // Act
      final names = errors.map((error) => error.name).toList();

      // Assert
      expect(names, [
        'NotInitializedError',
        'PreferenceInvalidKeyError',
        'PreferenceKeyConflictError',
        'PreferenceEncryptionConflictError',
        'PreferenceInvalidBoundsError',
      ]);
    });
  });

  group('a declaration to fix', () {
    test('each error names itself and the key to change', () {
      // Arrange
      const key = PreferenceKey('theme');
      final errors = <PreferenceSetupError>[
        PreferenceInvalidKeyError(' '),
        PreferenceKeyConflictError(key: key, first: bool, second: int),
        PreferenceEncryptionConflictError(key),
        PreferenceInvalidValuesError(key: key, values: const <Enum>[], defaultValue: null),
        PreferenceInvalidValuesError(key: key, values: TextDirection.values, defaultValue: Axis.vertical),
      ];

      // Act
      final messages = errors.map((error) => error.toString()).toList();

      // Assert
      expect(messages[0], startsWith('PreferenceInvalidKeyError: The key " " is empty'));
      expect(
        messages[1],
        'PreferenceKeyConflictError: The key "theme" is used by a bool and by a int: give each '
        'preference a key of its own.',
      );
      expect(messages[2], startsWith('PreferenceEncryptionConflictError: The key "theme"'));
      expect(messages[3], contains('is declared with no value'));
      expect(messages[4], contains('the default value Axis.vertical, which is not among its values'));
    });
  });
}

/// What [read] throws.
Object? _errorOf(Object? Function() read) {
  try {
    read();
  } on Object catch (error) {
    return error;
  }
  return null;
}
