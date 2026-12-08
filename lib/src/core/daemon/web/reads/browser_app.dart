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

import 'dart:async';
import 'dart:js_interop';

import 'package:fiber_services/src/core/daemon/model/identity/app_info.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_globals.dart';
import 'package:flutter/foundation.dart';

/// Fetches the app described by `version.json` once for every caller.
///
/// Concurrent reads share one request. A server that answers without the
/// file is believed for good; a request that fails is tried again on the
/// next read after [retryAfter].
@internal
final class BrowserAppReader {
  /// How long a failed request is trusted before trying again.
  static const Duration retryAfter = Duration(seconds: 60);
  static final Stopwatch _clock = Stopwatch()..start();
  Future<AppInfo?>? _fetch;
  Duration? _failedAt;

  /// A reader that has fetched nothing yet.
  BrowserAppReader();

  /// The app, `null` when the server does not describe it.
  Future<AppInfo?> read() {
    final failedAt = _failedAt;
    if (failedAt != null && _clock.elapsed - failedAt >= retryAfter) {
      _failedAt = null;
      _fetch = null;
    }
    return _fetch ??= _fetchApp();
  }

  Future<AppInfo?> _fetchApp() async {
    try {
      final response = await browserFetch('version.json').toDart;
      if (!response.ok) return null;
      final json = (await response.json().toDart).dartify();
      if (json is! Map<Object?, Object?>) return null;
      String text(String key) => switch (json[key]) {
        final String value => value,
        _ => '',
      };
      return AppInfo(
        name: text('app_name'),
        packageName: text('package_name'),
        version: text('version'),
        buildNumber: text('build_number'),
      );
    } on Object {
      _failedAt = _clock.elapsed;
      return null;
    }
  }
}
