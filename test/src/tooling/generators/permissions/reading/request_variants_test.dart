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

import 'package:fiber_services/src/tooling/generators/permissions/reading/request_variants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a request without options gives the defaults of its kind', () {
    // Arrange
    const kinds = ['location', 'calendar', 'bluetooth', 'camera'];

    // Act
    final defaults = [for (final kind in kinds) RequestVariants.forKind(kind).defaults];

    // Assert
    expect(defaults, [
      ['precise'],
      ['full'],
      ['scan', 'connect'],
      <String>[],
    ]);
  });

  test('the options of a request give its variants', () {
    // Arrange
    final location = RequestVariants.forKind('location');
    final calendar = RequestVariants.forKind('calendar');
    final bluetooth = RequestVariants.forKind('bluetooth');

    // Act
    final variants = [
      location.fromOptions({'precision': 'approximate', 'isAlways': 'true'}),
      location.fromOptions({}),
      calendar.fromOptions({'isWriteOnly': 'true'}),
      bluetooth.fromOptions({'uses': 'advertise'}),
      bluetooth.fromOptions({'uses': null}),
      RequestVariants.forKind('camera').fromOptions({'isAlways': 'true'}),
    ];

    // Assert
    expect(variants, [
      ['approximate', 'always'],
      ['precise'],
      ['writeOnly'],
      ['advertise'],
      ['scan', 'connect'],
      <String>[],
    ]);
  });
}
