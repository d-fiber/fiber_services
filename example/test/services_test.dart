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
import 'package:fiber_services/testing.dart' show FakeMemberMissingError;
import 'package:fiber_services_example/gen/fakes.g.dart';
import 'package:fiber_services_example/gen/services.g.dart';
import 'package:fiber_services_example/src/app_preferences.dart';
import 'package:fiber_services_example/src/greeting_service.dart';
import 'package:fiber_services_example/src/preferences/page_preferences.dart';
import 'package:fiber_services_example/src/preferences/tap_goal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('initialize starts the services behind their getters', () async {
    final storage = MemoryPreferencesStorage();

    await FiberServices.startForTest(preferences: storage);

    expect(Services.stats.launchCounter.count, 1);
    expect(Services.greeting.message, contains('stranger'));
    expect(Services.greeting, same(Services.greeting));
  });

  test('the greeting reads the clock its constructor asks for', () async {
    await FiberServices.startForTest();
    await AppPreferences.name.set('Ada');
    final greeting = GreetingServiceImpl(FakeClockService(now: Observable.constant(DateTime(2026, 1, 1, 9))));

    final text = greeting.message;

    expect(text, 'Good morning, Ada.');
  });

  test('reset forgets the services', () async {
    await FiberServices.startForTest();

    await Services.reset();

    expect(() => Services.clock, throwsA(isA<ServicesNotInitializedError>()));
  });

  test('the launch count is kept from one launch to the next', () async {
    final storage = MemoryPreferencesStorage();
    await FiberServices.startForTest(preferences: storage);
    await FiberServices.reset();

    await FiberServices.startForTest(preferences: storage);

    expect(Services.stats.launchCounter.count, 2);
  });

  test('preferences are read, written and watched', () async {
    await FiberServices.startForTest();
    final themes = <ThemeMode>[];
    AppPreferences.theme.stream.listen(themes.add);

    await AppPreferences.name.set('Ada');
    await AppPreferences.isExcited.update((excited) => !excited);
    await AppPreferences.theme.set(ThemeMode.light);
    await pumpEventQueue();

    expect(AppPreferences.name.value, 'Ada');
    expect(AppPreferences.isExcited.value, isTrue);
    expect(themes, [ThemeMode.system, ThemeMode.light]);
    expect(Services.greeting.message, endsWith('Ada!'));
  });

  test('a model is kept as its own JSON', () async {
    final storage = MemoryPreferencesStorage();
    await FiberServices.startForTest(preferences: storage);

    await PagePreferences.goal.set(const TapGoal(count: 20, label: 'twenty'));

    expect(storage.values['goal'], '{"count":20,"label":"twenty"}');
    expect(PagePreferences.goal.value.label, 'twenty');
  });

  test('a fake names the member the test did not give it', () {
    final greeting = FakeGreetingService();

    Object? read() => greeting.message;

    expect(
      read,
      throwsA(
        isA<FakeMemberMissingError>()
            .having((error) => error.fake, 'fake', 'FakeGreetingService')
            .having((error) => error.member, 'member', 'message'),
      ),
    );
  });
}
