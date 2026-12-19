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
import 'package:fiber_services/testing.dart';
import 'package:services/gen/fakes.g.dart';
import 'package:services/src/greeting_service.dart';

GreetingServiceImpl _greetingAt({required DateTime time, String? name, bool isExcited = false}) => GreetingServiceImpl(
  clock: FakeClockService(now: Observable.constant(time)),
  profile: FakeProfileService(name: Observable.constant(name), isExcited: Observable.constant(isExcited)),
);

void main() {
  test('the greeting reads the clock and the profile it asks for', () {
    final greeting = _greetingAt(time: DateTime(2026, 1, 1, 9), name: 'Ada');

    final text = greeting.message();

    expect(text, 'Good morning, Ada.');
  });

  test('the greeting follows the time of the day', () {
    final afternoon = _greetingAt(time: DateTime(2026, 1, 1, 15));
    final evening = _greetingAt(time: DateTime(2026, 1, 1, 20));

    final texts = [afternoon.message(), evening.message()];

    expect(texts, ['Good afternoon, stranger.', 'Good evening, stranger.']);
  });

  test('an excited user is greeted with an exclamation mark', () {
    final greeting = _greetingAt(time: DateTime(2026, 1, 1, 9), name: 'Ada', isExcited: true);

    final text = greeting.message();

    expect(text, 'Good morning, Ada!');
  });

  test('a fake names the member the test did not give it', () {
    final greeting = FakeGreetingService();

    Object? read() => greeting.message();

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
