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
import 'package:fiber_services_example/gen/services.g.dart';
import 'package:fiber_services_example/src/app_preferences.dart';
import 'package:fiber_services_example/src/clock_service.dart';
import 'package:fiber_services_example/src/greeting_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/services_bed.dart';

final class _MorningClock implements ClockService {
  @override
  Observable<DateTime> get now =>
      Observable(value: DateTime(2026, 1, 1, 9), stream: const Stream.empty());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(stopServices);

  test('initialize starts the services behind their getters', () async {
    // Arrange
    final storage = MemoryPreferencesStorage();

    // Act
    await startServices(storage);

    // Assert
    expect(Services.stats.launchCounter.count, 1);
    expect(Services.greeting.message, contains('stranger'));
    expect(Services.greeting, same(Services.greeting));
  });

  test('the greeting reads the clock its constructor asks for', () async {
    // Arrange
    await Preferences.initialize(storage: MemoryPreferencesStorage());
    await AppPreferences.name.set('Ada');
    final greeting = GreetingServiceImpl(_MorningClock());

    // Act
    final text = greeting.message;

    // Assert
    expect(text, 'Good morning, Ada.');
  });

  test('dispose releases the services', () async {
    // Arrange
    await startServices();
    var isClosed = false;
    Services.clock.now.stream.listen(null, onDone: () => isClosed = true);

    // Act
    await Services.dispose();
    await pumpEventQueue();

    // Assert
    expect(isClosed, isTrue);
    expect(() => Services.clock, throwsA(isA<ServicesNotInitializedError>()));
  });

  test('the launch count is kept from one launch to the next', () async {
    // Arrange
    final storage = MemoryPreferencesStorage();
    await startServices(storage);
    await stopServices();

    // Act
    await startServices(storage);

    // Assert
    expect(Services.stats.launchCounter.count, 2);
  });

  test('preferences are read, written and watched', () async {
    // Arrange
    await startServices();
    final themes = <ThemeMode>[];
    AppPreferences.theme.stream.listen(themes.add);

    // Act
    await AppPreferences.name.set('Ada');
    await AppPreferences.excited.update((excited) => !excited);
    await AppPreferences.theme.set(ThemeMode.light);
    await pumpEventQueue();

    // Assert
    expect(AppPreferences.name.value, 'Ada');
    expect(AppPreferences.excited.value, isTrue);
    expect(themes, [ThemeMode.system, ThemeMode.light]);
    expect(Services.greeting.message, endsWith('Ada!'));
  });
}
