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

import 'package:fiber_services/src/events/definition/event_name.dart';
import 'package:fiber_services/src/events/hub/event_log.dart';
import 'package:flutter/foundation.dart';

/// Delivers the events of the services, in memory: one broadcast
/// controller per event, the events in the order they were sent, and the
/// listeners of an event in the order they listened.
///
/// An event sent while another one is delivered waits in a queue, and is
/// delivered once every listener of the first one ran: delivery is breadth
/// first, never nested, so the order of the sends holds and the stack does
/// not grow. While [hold] lasts, as when the services start, the events
/// wait in the queue until [release].
///
/// ```dart
/// EventHub.instance.hold();
/// await createServices();
/// EventHub.instance.release(); // delivers what the services sent in their initialize()
/// ```
@internal
final class EventHub {
  /// The hub of the app.
  static final EventHub instance = EventHub._();

  /// Whether a listener that throws is also handed to the zone it listened
  /// in, once logged, so that a test where a listener throws fails: true in
  /// a debug build.
  @visibleForTesting
  bool isReportingToZone = kDebugMode;

  /// The channel of each event, created when it is first listened to or
  /// sent.
  final Map<EventName, _Channel> _channels = {};

  /// The events waiting to be delivered, in the order they were sent.
  final List<_Pending> _queue = [];

  /// The listens, cancelled by [reset].
  final List<StreamSubscription<Object>> _subscriptions = [];

  /// Whether [hold] holds the events.
  bool _isHeld = false;

  /// Whether the queue is being delivered.
  bool _isDelivering = false;

  EventHub._();

  /// Calls [onData] with each event [name] from now on, and [onDone] once
  /// [reset] closed it.
  ///
  /// A listener that throws, or whose future fails, is logged; in a debug
  /// build its error is also handed to the zone of the listen.
  StreamSubscription<T> listen<T extends Object>({
    required EventName name,
    required void Function(T event)? onData,
    void Function()? onDone,
  }) {
    final zone = Zone.current;
    final Object? Function(T event)? handler = onData;
    void fail(Object error, StackTrace stackTrace) {
      EventLog(name).listenerFailed(error: error, stackTrace: stackTrace);
      if (isReportingToZone) zone.handleUncaughtError(error, stackTrace);
    }

    void deliver(T event) {
      if (handler == null) return;
      try {
        final result = handler(event);
        if (result is Future<Object?>) unawaited(result.then<void>((_) {}, onError: fail));
      } on Object catch (error, stackTrace) {
        fail(error, stackTrace);
      }
    }

    final subscription = _channelOf<T>(name).controller.stream.listen(deliver, onDone: onDone);
    _subscriptions.add(subscription);
    return subscription;
  }

  /// Sends [event], named [name], to its listeners: at once, or after the
  /// events before it when one is being delivered or [hold] holds them.
  void send<T extends Object>({required EventName name, required T event}) {
    _channelOf<T>(name);
    _queue.add(_Pending(name: name, event: event));
    _deliver();
  }

  /// Holds the events sent from now on until [release].
  void hold() => _isHeld = true;

  /// Delivers the events held since [hold], in the order they were sent,
  /// and those sent from now on at once.
  void release() {
    _isHeld = false;
    _deliver();
  }

  /// Closes every listen, which calls its `onDone`, drops the events not
  /// delivered yet and forgets the channels, so that the next start begins
  /// from nothing.
  Future<void> reset() async {
    final subscriptions = [..._subscriptions];
    final channels = [..._channels.values];
    _subscriptions.clear();
    _channels.clear();
    _queue.clear();
    _isHeld = false;
    for (final channel in channels) {
      await channel.controller.close();
    }
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  _Channel<T> _channelOf<T extends Object>(EventName name) =>
      _channels.putIfAbsent(name, _Channel<T>.new) as _Channel<T>;

  void _deliver() {
    if (_isHeld || _isDelivering) return;
    _isDelivering = true;
    try {
      while (_queue.isNotEmpty && !_isHeld) {
        final pending = _queue.removeAt(0);
        _channels[pending.name]?.add(pending.event);
      }
    } finally {
      _isDelivering = false;
    }
  }
}

/// The controller of one event.
final class _Channel<T extends Object> {
  final StreamController<T> controller = StreamController<T>.broadcast(sync: true);

  void add(Object event) => controller.add(event as T);
}

/// An event waiting to be delivered.
final class _Pending {
  final EventName name;
  final Object event;

  const _Pending({required this.name, required this.event});
}
