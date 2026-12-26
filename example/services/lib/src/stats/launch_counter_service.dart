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

part '../../gen/log/stats/launch_counter_service.g.dart';

final PreferenceInt _launchCount = PreferenceInt(key: 'launch_count', min: 0);

@Log(tag: 'launch_counter')
abstract final class LaunchCounterLogs {
  @InfoLog('Launch {count}.')
  void launched({required int count});
}

/// How many times the app was launched, this launch included.
abstract interface class LaunchCounterService {
  /// The number of launches, counted once the services start.
  Observable<int> get count;
}

@Service()
final class LaunchCounterServiceImpl extends ServiceImpl implements LaunchCounterService {
  @override
  Observable<int> get count => _launchCount.observable();

  @override
  Future<void> initialize() async {
    await saveLaunchCount();
    logLaunched();
  }
}

extension on LaunchCounterServiceImpl {
  Future<bool> saveLaunchCount() => _launchCount.update((current) => current + 1);

  void logLaunched() => log.launchCounter.launched(count: _launchCount.value);
}
