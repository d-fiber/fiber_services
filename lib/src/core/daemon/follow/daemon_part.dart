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

import 'package:fiber_observable/observable.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_hub.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_listener.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_mask.dart';
import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:fiber_services/src/core/daemon/platform/device_family.dart';
import 'package:flutter/foundation.dart';

/// One part of the device, like the battery or the network, that the app
/// reads and follows as any other observable.
///
/// Use it where the app adapts to the device. [value] gives the last state
/// known at once, [stream] tells each change, and [read] asks the device
/// now when the last state known is not enough. Since a part is an
/// `Observable`, it goes wherever one is expected, such as `map`,
/// `combineWith` or `Combined`:
///
/// ```dart
/// final battery = Daemon.instance.battery;
///
/// battery.stream.listen((battery) => showLevel(battery.level));
/// battery.value?.level;             // the last level known, or null
/// final now = await battery.read(); // asked to the device now
///
/// final isOnline = Daemon.instance.network.map(
///   (network) => network?.isOnline ?? false,
/// );
/// ```
///
/// The device watches a part only while its [stream] has a listener, so a
/// part nobody follows costs nothing. A value made from a part with `map`
/// or `Combined` follows it until that value is closed. Check
/// [isSupported] first where a part may not exist: on such a platform the
/// stream never emits, so `stream.first` would wait forever.
base class DaemonPart<T extends Object> implements Observable<T?> {
  /// The topic this part watches, the one to give `Daemon.watch` to follow
  /// it with other parts.
  final DaemonTopic topic;
  final T? Function(DeviceState state) _select;
  final TopicHub _hub;
  final Set<DeviceFamily> _families;
  T? _value;

  /// The listeners of [stream]. The list is replaced, never changed, so a
  /// change walks it safely.
  List<MultiStreamController<T>> _controllers = const [];
  bool _isClosed = false;

  /// A part of [topic], whose value [_select] takes from each state that
  /// [_hub] hands out, reported on the systems of [_families].
  @internal
  DaemonPart({
    required this.topic,
    required this._select,
    required this._hub,
    required this._families,
  }) {
    final state = _hub.state;
    if (state != null && _hub.reports(topic)) _value = _select(state);
    _hub.addListener(
      TopicListener(
        mask: topic.bit,
        onChanged: _onDeviceChanged,
        onReset: _reset,
      ),
    );
  }

  /// Whether the platform the app runs on reports this part.
  ///
  /// Where it does not, [value] and [read] give `null` and [stream] never
  /// emits, so do not wait for its first value:
  ///
  /// ```dart
  /// final thermal = Daemon.instance.thermal;
  /// if (thermal.isSupported) {
  ///   thermal.stream.listen(onThermal);
  /// }
  /// ```
  bool get isSupported => _families.contains(DeviceFamily.current);

  /// The last value known of this part: `null` until the part is first
  /// read or followed, and on a platform that does not report it.
  ///
  /// It stays as it was once nobody follows the part, and a failed read
  /// keeps it too, so it may be old; [read] gives the value now.
  @override
  T? get value => _value;

  /// The last value known at once, when there is one, then each change.
  ///
  /// The device watches this part from the first listener to the last
  /// cancel, so cancel the subscription when you no longer need it. An
  /// equal value is never sent twice, and a part the platform does not
  /// report sends nothing.
  ///
  /// After the part slept, the first value a new listener gets is the last
  /// one known before the sleep; the current one follows as soon as the
  /// device answers.
  @override
  Stream<T> get stream => Stream<T>.multi(_onListen, isBroadcast: true);

  /// The value of this part asked to the device now, `null` when the
  /// platform does not report it.
  ///
  /// Use it for a decision taken once, such as checking the battery before
  /// a large upload: the device answers without watching the part
  /// afterwards. While the part is followed, the answer is the last value
  /// the device pushed, without a call. The answer also becomes [value],
  /// and the listeners of [stream] get it when it changed.
  ///
  /// ```dart
  /// final battery = await Daemon.instance.battery.read();
  /// if (battery?.isPluggedIn ?? false) {
  ///   await uploadBackups();
  /// }
  /// ```
  Future<T?> read() async {
    final state = await _hub.read({topic});
    if (state == null) return null;
    return _take(state);
  }

  /// Ends every listener of [stream], for the tests.
  @internal
  void close() {
    _isClosed = true;
    final controllers = _controllers;
    _controllers = const [];
    for (final controller in controllers) {
      unawaited(controller.close());
    }
  }

  void _onListen(MultiStreamController<T> controller) {
    if (_isClosed) {
      unawaited(controller.close());
      return;
    }
    final value = _value;
    if (value != null) controller.add(value);
    _controllers = [..._controllers, controller];
    controller.onCancel = () => _onCancel(controller);
    if (_controllers.length == 1) _hub.retain(topic);
  }

  void _onCancel(MultiStreamController<T> controller) {
    final before = _controllers.length;
    _controllers = [
      for (final listening in _controllers)
        if (!identical(listening, controller)) listening,
    ];
    if (before > 0 && _controllers.isEmpty) _hub.release(topic);
  }

  /// Takes the new value from [state] while the hub reports this topic. A
  /// topic nobody follows anymore keeps its last value.
  void _onDeviceChanged(DeviceState? state, int changed) {
    if (state == null || !_hub.reports(topic)) return;
    _take(state);
  }

  void _reset() => _value = null;

  /// The value of this part in [state], kept as [value] and sent to the
  /// listeners when it changed. A `null` keeps the last value, unless an
  /// override says the part has none.
  T? _take(DeviceState state) {
    final next = _select(state);
    if (next == null) {
      if (_hub.isOverridden) _value = null;
      return null;
    }
    if (next == _value) return next;
    _value = next;
    for (final controller in _controllers) {
      controller.add(next);
    }
    return next;
  }
}
