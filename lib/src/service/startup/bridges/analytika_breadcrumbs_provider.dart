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

import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_services_analytika/fiber_services_analytika.dart';
import 'package:meta/meta.dart';

/// Adds the breadcrumbs of `Analytika` to each error and fatal entry of
/// `Logan`, under [dataKey]: the last screens with their times and the
/// last taps with their targets, never a text nor a position.
///
/// It lives here because this is the one place that starts both packages,
/// which do not know each other. It adds nothing while `Analytika` recorded
/// nothing, as when no service called `Analytika.initialize()`.
@internal
final class AnalytikaBreadcrumbsProvider implements LogContextProvider {
  /// The key of the breadcrumbs in the data of an entry.
  static const LogDataKey dataKey = LogDataKey('analytika');

  /// The provider of the breadcrumbs of the analytics.
  const AnalytikaBreadcrumbsProvider();

  @override
  LogDataKey get key => dataKey;

  @override
  LogContextData? describe() {
    if (!Analytika.isInitialized.value) return null;
    try {
      final breadcrumbs = Analytika.breadcrumbs.latest().value;
      return breadcrumbs.isEmpty ? null : LogContextData(breadcrumbs.toJson());
    } on AnalytikaException {
      return null;
    }
  }
}
