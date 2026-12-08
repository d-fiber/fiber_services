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

import 'package:fiber_services/src/core/preferences/encryption/opened_values.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:fiber_services/src/core/preferences/store/loaded_values.dart';
import 'package:flutter_test/flutter_test.dart';

const PreferenceKey _count = PreferenceKey('count');

void main() {
  group('loaded values', () {
    test('leave out the rows that hold no JSON or the JSON null', () {
      // Arrange
      const opened = OpenedValues.plain({
        'count': '3',
        'broken': '{oops',
        'empty': 'null',
      });

      // Act
      final values = LoadedValues(opened);

      // Assert
      expect(values.keys, {_count});
      expect(values.jsonOf(_count), 3);
    });

    test('hold the decoded JSON of a write, the same object until the '
        'next one', () {
      // Arrange
      final values = LoadedValues(const OpenedValues.plain({}))
        ..hold(key: _count, json: '[1, 2]');

      // Act
      final first = values.jsonOf(_count);
      final second = values.jsonOf(_count);

      // Assert
      expect(first, [1, 2]);
      expect(identical(first, second), isTrue);
    });

    test('remember which keys the storage keeps encrypted', () {
      // Arrange
      final values = LoadedValues(
        OpenedValues.decrypted(
          json: const {'count': '1'},
          encrypted: const {'count'},
          rejected: const {},
        ),
      );

      // Act
      final wasEncrypted = values.isStoredEncrypted(_count);
      values.markPlain(_count);

      // Assert
      expect(wasEncrypted, isTrue);
      expect(values.isStoredEncrypted(_count), isFalse);
    });

    test('forget a key, and every key', () {
      // Arrange
      final values = LoadedValues(
        const OpenedValues.plain({'count': '1', 'name': '"Ada"'}),
      );

      // Act
      values.forget(_count);
      final keysAfterForget = values.keys;
      values.forgetAll();

      // Assert
      expect(keysAfterForget, {const PreferenceKey('name')});
      expect(values.isEmpty, isTrue);
    });

    test('remember the rows they could not read, until one is held or '
        'forgotten', () {
      // Arrange
      final values = LoadedValues(
        const OpenedValues.plain({'broken': '{oops', 'empty': 'null'}),
      );
      const broken = PreferenceKey('broken');
      const empty = PreferenceKey('empty');

      // Act
      final before = [values.hasRow(broken), values.hasRow(empty)];
      values
        ..hold(key: broken, json: '1')
        ..forget(empty);

      // Assert
      expect(before, [isTrue, isTrue]);
      expect(values.contains(broken), isTrue);
      expect(values.hasRow(empty), isFalse);
      expect(values.isEmpty, isFalse);
    });

    test('count rows they could not read as rows, but not as keys', () {
      // Arrange
      final values = LoadedValues(
        const OpenedValues.plain({'broken': '{oops'}),
      );

      // Act
      final keys = values.keys;

      // Assert
      expect(keys, isEmpty);
      expect(values.isEmpty, isFalse);
    });

    test('hold a decoded value given without decoding the text again', () {
      // Arrange
      final values = LoadedValues(const OpenedValues.plain({}));
      final text = 'x' * 10;

      // Act
      values.hold(key: _count, json: '"$text"', decoded: text);

      // Assert
      expect(identical(values.jsonOf(_count), text), isTrue);
    });
  });
}
