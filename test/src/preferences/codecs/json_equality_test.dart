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

import 'dart:convert';

import 'package:fiber_services/src/preferences/codecs/json_equality.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/negative_zero.dart';

/// An object `jsonEncode` turns into JSON through its `toJson`.
final class _Tag {
  final String name;

  const _Tag(this.name);

  Map<String, Object?> toJson() => {'name': name};
}

void main() {
  group('isSameJson', () {
    final pairs = <String, List<Object?>>{
      'two equal texts': ['a', 'a'],
      'two texts': ['a', 'b'],
      'an int and the same double': [1, 1.0],
      'two equal doubles': [1.5, 1.5],
      'a text and a number': ['1', 1],
      'a boolean and a number': [true, 1],
      'null and null': [null, null],
      'null and a text': [null, 'null'],
      'two lists of the same items': [
        ['a', 1, null],
        ['a', 1, null],
      ],
      'two lists in another order': [
        ['a', 'b'],
        ['b', 'a'],
      ],
      'a list and a longer one': [
        ['a'],
        ['a', 'a'],
      ],
      'two maps of the same entries in the same order': [
        {
          'a': 1,
          'b': [true],
        },
        {
          'a': 1,
          'b': [true],
        },
      ],
      'two maps of the same entries in another order': [
        {'a': 1, 'b': 2},
        {'b': 2, 'a': 1},
      ],
      'two maps whose values differ deep down': [
        {
          'a': [
            {'b': 1},
          ],
        },
        {
          'a': [
            {'b': 2},
          ],
        },
      ],
      'a list and a map': [<Object?>[], <String, Object?>{}],
      'two equal unpaired surrogates': ['\uD800', '\uD800'],
    };

    for (final pair in pairs.entries) {
      test('tells ${pair.key} as their JSON texts do', () {
        // Arrange
        final a = pair.value[0];
        final b = pair.value[1];

        // Act
        final isSame = isSameJson(a: a, b: b);

        // Assert
        expect(isSame, jsonEncode(a) == jsonEncode(b));
      });
    }

    test('leaves to the texts a value that is not JSON', () {
      // Arrange
      const tag = _Tag('a');

      // Act
      final isSameInside = isSameJson(
        a: {'tag': tag},
        b: {
          'tag': {'name': 'a'},
        },
      );
      final isSameAlone = isSameJson(a: tag, b: tag);
      final isSameWhenInfinite = isSameJson(a: double.infinity, b: double.infinity);
      final isSameWithIntKeys = isSameJson(a: {1: 'a'}, b: {1: 'a'});

      // Assert
      expect(isSameInside, isNull);
      expect(isSameAlone, isNull);
      expect(isSameWhenInfinite, isNull);
      expect(isSameWithIntKeys, isNull);
    });

    test('compares a list of a hundred thousand texts', () {
      // Arrange
      final a = [for (var i = 0; i < 100000; i++) 'item $i'];
      final b = [...a];

      // Act
      final isSame = isSameJson(a: a, b: b);
      b[99999] = 'changed';
      final isChanged = isSameJson(a: a, b: b);

      // Assert
      expect(isSame, isTrue);
      expect(isChanged, isFalse);
    });
  });

  group('the sign of zero', () {
    test('-0.0 differs from 0.0, alone and inside JSON', () {
      // Arrange
      final negative = negativeZero;
      const double positive = 0;

      // Act
      final isSameAlone = isSameJson(a: negative, b: positive);
      final isSameInside = isSameJson(a: [negative], b: [positive]);
      final isSame = isSameJson(a: {'a': negative}, b: {'a': negative});

      // Assert
      expect(isSameAlone, isFalse);
      expect(isSameInside, isFalse);
      expect(isSame, isTrue);
    });

    test('isSameValue tells -0.0 from 0.0 and keeps the rest of ==', () {
      // Arrange
      final negative = negativeZero;

      // Act
      final isZero = isSameValue(a: negative, b: 0.0);
      final isSameWhenNegative = isSameValue(a: negative, b: negative);
      final isSameWhenMixed = isSameValue(a: 1, b: 1.0);
      final isSameWhenText = isSameValue(a: 'a', b: 'a');
      final isSameWhenNan = isSameValue(a: double.nan, b: double.nan);

      // Assert
      expect(isZero, isFalse);
      expect(isSameWhenNegative, isTrue);
      expect(isSameWhenMixed, isTrue);
      expect(isSameWhenText, isTrue);
      expect(isSameWhenNan, isFalse);
    });
  });
}
