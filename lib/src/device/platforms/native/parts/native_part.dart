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

import 'package:fiber_services/src/device/model/daemon_topic.dart';
import 'package:fiber_services/src/device/platforms/native/channel/platform_call.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One part of the device read by the native code, holding its last value.
///
/// A subclass names its bridge in [currentMessage], [listenOnHost] and
/// [setUpReceiver], turns the message into the model of the part in
/// [toModel], and forwards each change to [receive]. A failure of the
/// platform never escapes and keeps the last value.
///
/// The native code answers a listen with the current value, so starting a
/// part costs one message. Its changes are received only while it listens.
@internal
abstract base class NativePart<M extends Object, T extends Object> {
  /// The messenger of the bridge, the default one when `null`.
  @protected
  final BinaryMessenger? messenger;
  final VoidCallback _onChanged;
  T? _value;
  bool _isListening = false;

  /// Counts the values received, so that an answer to a call made before a
  /// change never overwrites it.
  int _receiveCount = 0;

  /// A part on [messenger] telling [_onChanged] about each value the native
  /// code sends.
  NativePart({required this.messenger, required this._onChanged});

  /// The part of the device this bridge carries.
  DaemonTopic get topic;

  /// The last value read or sent by the native code, `null` before the
  /// first one or when the platform cannot report it.
  T? get value => _value;

  /// Whether the native observers of this part run.
  bool get isListening => _isListening;

  /// Reads the current value from the native code and keeps it. Nothing
  /// is asked while the part listens with a value, since the changes keep
  /// it current; a failure keeps the last value.
  Future<void> refresh() async {
    if (_isListening && _value != null) return;
    final countBefore = _receiveCount;
    final fresh = await guardPlatformCall(_read);
    if (fresh == null || _receiveCount != countBefore) return;
    _value = fresh;
  }

  /// Starts the native observers of this part when [isListening] is true,
  /// stops them otherwise, keeping the value the native code answers.
  Future<void> listen(bool isListening) async {
    if (isListening == _isListening) return;
    _isListening = isListening;
    setUpReceiver(isListening);
    final countBefore = _receiveCount;
    final current = await guardPlatformCall(() => listenOnHost(isListening));
    if (!isListening || !_isListening || current == null) return;
    if (_receiveCount != countBefore) return;
    _value = toModel(current);
  }

  /// Asks the native code for the current message of this part, `null`
  /// when it has none.
  @protected
  Future<M?> currentMessage();

  /// Asks the native code to start or stop the observers of this part,
  /// answering the current message when it starts.
  @protected
  Future<M?> listenOnHost(bool isListening);

  /// Registers this part as the receiver of the changes of its bridge
  /// while [isListening] is true, and unregisters it otherwise.
  @protected
  void setUpReceiver(bool isListening);

  /// The model of the part described by [message].
  @protected
  T toModel(M message);

  /// Keeps the value the native code sent in [message], then reports the
  /// change. A message received while not listening is dropped.
  @protected
  void receive(M message) {
    if (!_isListening) return;
    _receiveCount++;
    _value = toModel(message);
    _onChanged();
  }

  /// Keeps [model], a value the native code answered outside a change,
  /// and reports it while listening.
  @protected
  void keep(T model) {
    _receiveCount++;
    _value = model;
    if (_isListening) _onChanged();
  }

  Future<T?> _read() async {
    final message = await currentMessage();
    return message == null ? null : toModel(message);
  }
}
