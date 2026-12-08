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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/source/accessibility_device_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a phone reads every accessibility setting', (tester) async {
    // Arrange
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(boldText: true, invertColors: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final source = AccessibilityDeviceSource.phone();

    // Act
    final state = await source.read({DaemonTopic.accessibility});

    // Assert
    final accessibility = state?.accessibility;
    expect(accessibility?.isBoldText, isTrue);
    expect(accessibility?.isInvertColors, isTrue);
    expect(accessibility?.isScreenReaderOn, isFalse);
    expect(accessibility?.isHighContrast, isFalse);
    expect(accessibility?.isReduceMotion, isFalse);
    expect(accessibility?.textScale, 1);
  });

  testWidgets('the web reads the text size only, the other settings '
      'unknown', (tester) async {
    // Arrange
    tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        boldText: true,
        highContrast: true,
      )
      ..textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final source = AccessibilityDeviceSource.web();

    // Act
    final state = await source.read({DaemonTopic.accessibility});

    // Assert
    final accessibility = state?.accessibility;
    expect(accessibility?.textScale, 1.5);
    expect(accessibility?.isLargeText, isTrue);
    expect(accessibility?.isScreenReaderOn, isNull);
    expect(accessibility?.isBoldText, isNull);
    expect(accessibility?.isHighContrast, isNull);
    expect(accessibility?.isReduceMotion, isNull);
    expect(accessibility?.isInvertColors, isNull);
  });

  testWidgets('a followed source reports each change of the text size', (
    tester,
  ) async {
    // Arrange
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final source = AccessibilityDeviceSource.phone();
    final received = <DeviceState>[];
    await source.listen(
      topics: {DaemonTopic.accessibility},
      onChange: received.add,
    );
    addTearDown(() => source.listen(topics: {}, onChange: received.add));

    // Act
    tester.platformDispatcher.textScaleFactorTestValue = 1.32;

    // Assert
    expect(received.last.accessibility?.textScale, 1.3);
  });

  testWidgets('a source no longer followed stays silent', (tester) async {
    // Arrange
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final source = AccessibilityDeviceSource.phone();
    final received = <DeviceState>[];
    await source.listen(
      topics: {DaemonTopic.accessibility},
      onChange: received.add,
    );
    await source.listen(topics: {}, onChange: received.add);

    // Act
    tester.platformDispatcher.textScaleFactorTestValue = 2;

    // Assert
    expect(received, isEmpty);
  });
}
