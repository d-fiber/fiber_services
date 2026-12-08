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
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/store/key_bindings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('key bindings', () {
    test('tell the first preference read with a key', () {
      // Arrange
      final bindings = KeyBindings();

      // Act
      final isFirst = bindings.add(PreferenceString(key: 'name'));
      final isSecondFirst = bindings.add(PreferenceString(key: 'name'));

      // Assert
      expect(isFirst, isTrue);
      expect(isSecondFirst, isFalse);
    });

    test('refuse a preference of another type on the same key', () {
      // Arrange
      final bindings = KeyBindings()..add(PreferenceInt(key: 'shared'));

      // Act
      void bind() => bindings.add(PreferenceString(key: 'shared'));

      // Assert
      expect(
        bind,
        throwsA(
          isA<PreferenceKeyConflictError>()
              .having((error) => error.first, 'first', PreferenceInt)
              .having((error) => error.second, 'second', PreferenceString),
        ),
      );
    });

    test('refuse a plain and an encrypted preference on the same key', () {
      // Arrange
      final bindings = KeyBindings()..add(PreferenceString(key: 'token'));

      // Act
      void bind() =>
          bindings.add(PreferenceString(key: 'token', encrypted: true));

      // Assert
      expect(bind, throwsA(isA<PreferenceEncryptionConflictError>()));
    });

    test('tell whether a key is encrypted, false before its first read', () {
      // Arrange
      final bindings = KeyBindings()
        ..add(PreferenceString(key: 'token', encrypted: true));

      // Act
      final isTokenEncrypted = bindings.isEncrypted(
        const PreferenceKey('token'),
      );
      final isUnknownEncrypted = bindings.isEncrypted(
        const PreferenceKey('unknown'),
      );

      // Assert
      expect(isTokenEncrypted, isTrue);
      expect(isUnknownEncrypted, isFalse);
    });
  });
}
