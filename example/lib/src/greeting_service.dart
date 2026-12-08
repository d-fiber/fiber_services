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
import 'package:fiber_services_example/src/clock_service.dart';

/// Greets the user by the name kept in the preferences.
abstract interface class GreetingService {
  /// A greeting for the time of day, such as `Good morning, Ada.`.
  String get message;
}

/// The [GreetingService] that reads the hour from the [ClockService] its
/// constructor asks for.
///
/// It is lazy: it is created the first time `Services.greeting` is read.
@Service(lazy: true)
final class GreetingServiceImpl extends ServiceImpl implements GreetingService {
  final ClockService _clock;

  /// A greeting that reads the hour from [_clock].
  const GreetingServiceImpl(this._clock);

  @override
  String get message {
    final hour = _clock.now.value.hour;
    final moment = hour < 12
        ? 'Good morning'
        : hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    final name = AppPreferences.name.value ?? 'stranger';
    final end = AppPreferences.excited.value ? '!' : '.';
    return '$moment, $name$end';
  }
}
