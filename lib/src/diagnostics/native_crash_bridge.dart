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

import 'package:fiber_services/gen/bridge/blackbox/crash.g.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The native side of the crashes: the file it writes the crashes Dart
/// cannot see to as the app dies, and the device context it writes with
/// them.
///
/// In a browser, and where the plugin is not there, such as a unit test,
/// it has no file: [takePending] gives `null` and [keepContext] does
/// nothing.
@internal
final class NativeCrashBridge {
  final CrashHostApi _api;

  /// The bridge of [api], the generated host API when it is `null`.
  NativeCrashBridge({CrashHostApi? api}) : _api = api ?? CrashHostApi();

  /// The crashes the native side wrote since the last call, one JSON line
  /// each, and empties its file; `null` when there are none.
  Future<String?> takePending() async {
    if (kIsWeb) return null;
    try {
      return await _api.takePending();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Gives the native side [context], the JSON object of the device now,
  /// to write with the next crash.
  Future<void> keepContext(String context) async {
    if (kIsWeb) return;
    try {
      await _api.keepContext(context);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
