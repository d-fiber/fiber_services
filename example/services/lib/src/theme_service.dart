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

import '../models/appearance/app_theme.dart';

final PreferenceEnumeration<AppTheme> _theme = PreferenceEnumeration(
  key: 'theme',
  defaultValue: AppTheme.system,
  values: AppTheme.values,
);

/// The theme the app is shown in, kept between two launches.
abstract interface class ThemeService {
  /// The theme: `theme.value` now, `theme.stream` for each change.
  Observable<AppTheme> get theme;

  /// Moves [theme] to the next one, from system to light to dark and back.
  Future<void> showNextTheme();
}

@Service()
final class ThemeServiceImpl extends ServiceImpl implements ThemeService {
  @override
  Observable<AppTheme> get theme => _theme.observable();

  @override
  Future<void> showNextTheme() => saveTheme();
}

extension on ThemeServiceImpl {
  Future<bool> saveTheme() => _theme.update((current) => AppTheme.values[(current.index + 1) % AppTheme.values.length]);
}
