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

import 'package:fiber_services/src/core/preferences/preference/types/numbers/bounds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('clamp', () {
    test('keeps a value between its bounds', () {
      // Arrange
      const bounds = Bounds(min: 1, max: 9);

      // Act
      final clamped = bounds.clamp(5);

      // Assert
      expect(clamped, 5);
    });

    test('gives the nearest bound for a value out of them', () {
      // Arrange
      const bounds = Bounds(min: 0.8, max: 2);

      // Act
      final low = bounds.clamp(-4.5);
      final high = bounds.clamp(42);

      // Assert
      expect(low, 0.8);
      expect(high, 2.0);
    });

    test('ignores a bound that is null', () {
      // Arrange
      const bounds = Bounds(min: 0);

      // Act
      final clamped = bounds.clamp(1000);

      // Assert
      expect(clamped, 1000);
    });
  });

  group('isValid', () {
    test('refuses a min greater than max', () {
      // Arrange
      const bounds = Bounds(min: 9, max: 1);

      // Act
      final isValid = bounds.isValid;

      // Assert
      expect(isValid, isFalse);
      expect(const Bounds(max: 1).isValid, isTrue);
    });

    test('refuses a bound that is not a number', () {
      // Arrange
      const bounds = Bounds(min: double.nan);

      // Act
      final isValid = bounds.isValid;

      // Assert
      expect(isValid, isFalse);
    });
  });

  group('contains', () {
    test('tells a value out of its bounds', () {
      // Arrange
      const bounds = Bounds(min: 1, max: 9);

      // Act
      final contains = bounds.contains(10);

      // Assert
      expect(contains, isFalse);
      expect(const Bounds<int>().contains(10), isTrue);
    });
  });

  group('isBounded', () {
    test('is true once a single bound is given', () {
      // Arrange
      const unbounded = Bounds<double>();
      const bounded = Bounds<double>(max: 2);

      // Act
      final values = [unbounded.isBounded, bounded.isBounded];

      // Assert
      expect(values, [isFalse, isTrue]);
    });
  });
}
