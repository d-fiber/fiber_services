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
import 'package:fiber_services_example/src/app_preferences.dart';
import 'package:fiber_services_example/src/preferences/page_preferences.dart';
import 'package:fiber_services_example/src/preferences/preferences_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryPreferencesStorage storage;

  setUp(() async {
    storage = MemoryPreferencesStorage();
    await Preferences.initialize(storage: storage, keys: MemoryKeyStore());
  });

  tearDown(Preferences.dispose);

  Widget page() => const MaterialApp(home: PreferencesPage());

  testWidgets('a tap is counted and kept', (tester) async {
    // Arrange
    await tester.pumpWidget(page());

    // Act
    await tester.tap(find.text('Tap'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Tapped 1 times'), findsOneWidget);
    expect(PagePreferences.taps.isStored, isTrue);
  });

  testWidgets('a nickname typed is shown, and kept encrypted', (tester) async {
    // Arrange
    await tester.pumpWidget(page());

    // Act
    await tester.enterText(find.byType(TextField), 'Ada');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Hello, Ada'), findsOneWidget);
    expect(storage.values['nickname'], isNot(contains('"Ada"')));
  });

  testWidgets('the theme button moves to the next theme', (tester) async {
    // Arrange
    await tester.pumpWidget(page());

    // Act
    await tester.tap(find.text('Theme: system'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Theme: light'), findsOneWidget);
    expect(AppPreferences.theme.value, ThemeMode.light);
  });

  testWidgets('forgetting every preference brings back the defaults', (
    tester,
  ) async {
    // Arrange
    await PagePreferences.taps.set(4);
    await tester.pumpWidget(page());

    // Act
    await tester.tap(find.text('Forget every preference'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Tapped 0 times'), findsOneWidget);
    expect(storage.values, isEmpty);
  });
}
