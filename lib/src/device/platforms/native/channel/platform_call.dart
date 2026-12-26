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

import 'package:fiber_services/src/device/errors/report_daemon_error.dart';
import 'package:fiber_services/src/device/platforms/log/platform_log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How long a call to the native code may take before it counts as failed.
@internal
const Duration platformCallTimeout = Duration(seconds: 5);

/// Runs [call] on the native code and returns its result, or `null` when
/// the platform fails or does not answer within [platformCallTimeout].
///
/// Every call to the native code goes through it. A missing plugin (widget
/// tests, an unsupported platform) gives `null` silently. A platform error
/// or a call that never answers gives `null` and, in debug builds, is
/// printed to the console so that it is seen, without failing a widget
/// test that mocks the native code with errors. An answer that cannot be
/// decoded gives `null` and goes to `FlutterError.onError`, since the
/// native code and its bridge disagree.
@internal
Future<T?> guardPlatformCall<T>(Future<T> Function() call) =>
    guardPlatformCallWithin(call: call, timeout: platformCallTimeout);

/// [guardPlatformCall] with its own [timeout], for a call that may take
/// longer, such as a check of the network.
@internal
Future<T?> guardPlatformCallWithin<T>({required Future<T> Function() call, required Duration timeout}) async {
  try {
    return await call().timeout(timeout);
  } on MissingPluginException {
    return null;
  } on PlatformException catch (error) {
    if (kDebugMode && !_isMissingChannel(error)) {
      PlatformLog.failed(action: 'answer a call of the native code', error: error);
    }
    return null;
  } on TimeoutException {
    if (kDebugMode) {
      PlatformLog.failed(action: 'answer within ${timeout.inSeconds} s', error: 'timeout');
    }
    return null;
  } on Object catch (error, stack) {
    reportDaemonError(error: error, stack: stack, context: 'while decoding an answer of the native code');
    return null;
  }
}

/// Whether [error] means nothing answers on the channel: Pigeon reports a
/// missing native handler this way.
bool _isMissingChannel(PlatformException error) => error.code == 'channel-error';
