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

import 'package:fiber_services/src/core/daemon/native/platform_call.dart';
import 'package:fiber_services/src/core/daemon/source/event_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Events reported by the native code, like the shakes of a phone.
///
/// A subclass names its bridge in [setUpReceiver] and [listenOnHost], and
/// forwards each event to [report].
@internal
abstract base class NativeEventSource {
  /// The messenger of the bridge, the default one when `null`.
  @protected
  final BinaryMessenger? messenger;
  VoidCallback? _onEvent;

  /// A source on the default messenger, or on [messenger] in the tests.
  NativeEventSource([this.messenger]);

  /// This source as the [EventSource] a `DaemonEvent` listens to.
  EventSource get events =>
      (isListening, onEvent) =>
          listen(isListening: isListening, onEvent: onEvent);

  /// Starts or stops the native observers, reporting each event to
  /// [onEvent] while [isListening] is true.
  Future<void> listen({
    required bool isListening,
    required VoidCallback onEvent,
  }) async {
    _onEvent = isListening ? onEvent : null;
    setUpReceiver(isListening);
    await guardPlatformCall(() => listenOnHost(isListening));
  }

  /// Registers this source as the receiver of the native events while
  /// [isListening] is true, and unregisters it otherwise.
  @protected
  void setUpReceiver(bool isListening);

  /// Asks the native code to start or stop its observers.
  @protected
  Future<void> listenOnHost(bool isListening);

  /// Reports one event to the current listener, if any.
  @protected
  void report() => _onEvent?.call();
}
