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

import 'package:fiber_services/src/core/daemon/platform/device_family.dart';
import 'package:fiber_services/src/core/daemon/source/event_source.dart';
import 'package:flutter/foundation.dart';

/// Something the device does without holding a value, like a shake or a
/// wake-up from sleep.
///
/// Use it to react to the moment itself. Unlike a `DaemonPart`, there is
/// nothing to read: a listener only hears the events that happen after it
/// subscribed, and the device only watches for them while someone listens.
///
/// ```dart
/// Daemon.instance.shakes.stream.listen((_) => openFeedback());
/// ```
final class DaemonEvent {
  final EventSource _source;
  final Set<DeviceFamily> _families;

  /// The listeners of [stream]. The list is replaced, never changed, so an
  /// event walks it safely.
  List<MultiStreamController<void>> _controllers = const [];
  bool _isClosed = false;

  /// The events reported by [_source] on the systems of [_families].
  @internal
  DaemonEvent({required this._source, required this._families});

  /// Whether the platform the app runs on reports these events. Where it
  /// does not, [stream] stays open and silent.
  bool get isSupported => _families.contains(DeviceFamily.current);

  /// Each event from now on. Cancel the subscription when you no longer
  /// need it, so the device stops watching.
  Stream<void> get stream => Stream<void>.multi(_onListen, isBroadcast: true);

  /// Ends every listener of [stream], for the tests.
  @internal
  void close() {
    _isClosed = true;
    final controllers = _controllers;
    _controllers = const [];
    for (final controller in controllers) {
      unawaited(controller.close());
    }
    if (controllers.isNotEmpty) unawaited(_source(false, _report));
  }

  void _onListen(MultiStreamController<void> controller) {
    if (_isClosed) {
      unawaited(controller.close());
      return;
    }
    _controllers = [..._controllers, controller];
    controller.onCancel = () => _onCancel(controller);
    if (_controllers.length == 1) unawaited(_source(true, _report));
  }

  void _onCancel(MultiStreamController<void> controller) {
    final before = _controllers.length;
    _controllers = [
      for (final listening in _controllers)
        if (!identical(listening, controller)) listening,
    ];
    if (before > 0 && _controllers.isEmpty) {
      unawaited(_source(false, _report));
    }
  }

  void _report() {
    for (final controller in _controllers) {
      controller.add(null);
    }
  }
}
