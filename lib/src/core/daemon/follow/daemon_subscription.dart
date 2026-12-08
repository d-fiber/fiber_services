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

import 'package:fiber_services/src/core/daemon/hub/topic_hub.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_listener.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_mask.dart';
import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:flutter/foundation.dart';

/// A follower of several topics at once, returned by `Daemon.watch`.
///
/// Use it when the parts you need change over time: set [topics] again
/// instead of juggling one stream per part. [onChange] is called only when
/// one of [topics] changes; read the values from `Daemon.state`, and which
/// topics moved from [changedTopics].
///
/// ```dart
/// late final DaemonSubscription subscription;
/// subscription = Daemon.instance.watch(
///   topics: {DaemonTopic.network, DaemonTopic.battery},
///   onChange: () => refresh(subscription.changedTopics),
/// );
/// subscription.topics = {DaemonTopic.network};
/// subscription.cancel();
/// ```
final class DaemonSubscription {
  final TopicHub _hub;

  /// Called when one of [topics] changed.
  final VoidCallback onChange;
  Set<DaemonTopic> _topics;
  bool _isCancelled = false;

  /// What the hub calls on each change of the device, kept to be moved and
  /// removed.
  late final TopicListener _listener;

  /// The topics of this subscription that changed at the last call of
  /// [onChange], one bit per topic.
  int _changedMask = 0;

  /// A subscription to [topics] through [_hub], reporting to [onChange].
  @internal
  DaemonSubscription({
    required this._hub,
    required Set<DaemonTopic> topics,
    required this.onChange,
  }) : _topics = Set.unmodifiable(topics) {
    _topics.forEach(_hub.retain);
    _listener = TopicListener(mask: maskOf(_topics), onChanged: _onChanged);
    _hub.addListener(_listener);
  }

  /// The topics this subscription follows. Set it to follow others; once
  /// cancelled, setting it does nothing.
  Set<DaemonTopic> get topics => _topics;

  set topics(Set<DaemonTopic> topics) {
    if (_isCancelled || setEquals(topics, _topics)) return;
    topics.difference(_topics).forEach(_hub.retain);
    _topics.difference(topics).forEach(_hub.release);
    _topics = Set.unmodifiable(topics);
    _hub.moveListener(listener: _listener, mask: maskOf(_topics));
  }

  /// The topics of this subscription that changed at the last call of
  /// [onChange], empty before the first one.
  ///
  /// Read it inside [onChange] to refresh only what moved.
  Set<DaemonTopic> get changedTopics => topicsOf(_changedMask);

  /// Whether [cancel] was called.
  bool get isCancelled => _isCancelled;

  /// Stops this subscription: [onChange] is not called anymore. Calling it
  /// twice does nothing.
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    _hub.removeListener(_listener);
    _topics.forEach(_hub.release);
  }

  /// Calls [onChange] when one of [topics] is among the topics that
  /// [changed].
  void _onChanged(DeviceState? state, int changed) {
    if (_isCancelled) return;
    final mine = changed & _listener.mask;
    if (mine == 0) return;
    _changedMask = mine;
    onChange();
  }
}
