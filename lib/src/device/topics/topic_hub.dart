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
import 'package:fiber_services/src/device/model/daemon_topic.dart';
import 'package:fiber_services/src/device/model/device_state.dart';
import 'package:fiber_services/src/device/sources/device_source.dart';
import 'package:fiber_services/src/device/topics/topic_listener.dart';
import 'package:fiber_services/src/device/topics/topic_mask.dart';
import 'package:flutter/foundation.dart';

/// Counts the users of each topic, so the device only follows the topics
/// someone follows, and hands each change to the listeners of the topics
/// that changed.
///
/// A stream of a part or a `Daemon.follow` subscription calls [retain] when
/// it starts and [release] when it stops. A failure of the source or of a
/// listener goes to `FlutterError.onError` and the hub carries on; a call
/// to the source that never answers gives up after [callTimeout].
@internal
final class TopicHub {
  /// How long the hub waits for the source to start, stop or read topics
  /// before it reports the call as failed and moves on.
  static const Duration callTimeout = Duration(seconds: 10);
  final DeviceSource _source;

  /// How many users each topic has, by the index of the topic.
  final List<int> _users = List.filled(DaemonTopic.values.length, 0);

  /// The listeners of each topic, by the index of the topic. A list is
  /// replaced, never changed, so a change walks it safely.
  final List<List<TopicListener>> _listeners = List.filled(DaemonTopic.values.length, const []);
  DeviceState? _state;
  DeviceState? _override;

  /// The topics the source follows now.
  int _followedMask = 0;

  /// The followed topics whose value was read or pushed since they are
  /// followed: a read of them needs no call to the source.
  int _knownMask = 0;
  Set<DaemonTopic> _followed = const {};

  /// Counts the changes, so that a listener of several topics is told once
  /// per change.
  int _changeCount = 0;

  /// Counts the changes the source pushed, so that a read started before
  /// a push does not overwrite it.
  int _pushCount = 0;
  bool _isSyncQueued = false;

  /// Whether the next sync reads every followed topic again, after an
  /// override or a reset forgot their values.
  bool _isFullReadNeeded = false;
  bool _isDisposed = false;

  /// The last change of the followed set. Changes run one after the other,
  /// so a quick retain and release never leaves a topic awake.
  Future<void> _pendingSync = Future.value();

  /// A hub driving [_source], the source of the device.
  TopicHub(this._source);

  /// The last state the source reported, limited to [followed], or the
  /// override while there is one.
  DeviceState? get state => _state;

  /// The topics the device follows now.
  Set<DaemonTopic> get followed => _followed;

  /// Whether `debugOverride` replaces the device now.
  bool get isOverridden => _override != null;

  /// Whether the changes of [topic] reach the listeners now.
  bool reports(DaemonTopic topic) => _override != null || _followedMask & topic.bit != 0;

  /// Adds one user of [topic]; the first one starts following it.
  void retain(DaemonTopic topic) {
    _users[topic.index]++;
    if (_users[topic.index] == 1) _scheduleSync();
  }

  /// Removes one user of [topic]; the last one stops following it. Does
  /// nothing when [topic] has no user.
  void release(DaemonTopic topic) {
    if (_users[topic.index] == 0) return;
    _users[topic.index]--;
    if (_users[topic.index] == 0) _scheduleSync();
  }

  /// Reads [topics] once, followed or not, without changing what is
  /// followed. `null` when the platform cannot report it.
  ///
  /// A topic already followed, and known, is answered from the last state:
  /// the pushes of the source keep it current, and a read could only bring
  /// an older value.
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    final mask = maskOf(topics);
    final override = _override;
    if (override != null) return restrictToMask(state: override, mask: mask);
    final state = _state;
    if (state != null && mask != 0 && mask & ~_knownMask == 0) return restrictToMask(state: state, mask: mask);
    try {
      return await _source.read(topics).timeout(callTimeout);
    } on Object catch (error, stack) {
      reportDaemonError(error: error, stack: stack, context: 'while reading the device');
      return null;
    }
  }

  /// Calls [listener] after each change of a topic of its mask.
  void addListener(TopicListener listener) => _fileListener(listener: listener, mask: listener.mask);

  /// Stops calling [listener].
  void removeListener(TopicListener listener) {
    _unfileListener(listener: listener, mask: listener.mask);
    listener.mask = 0;
  }

  /// Makes [listener] follow the topics of [mask] instead of its own.
  void moveListener({required TopicListener listener, required int mask}) {
    _unfileListener(listener: listener, mask: listener.mask & ~mask);
    _fileListener(listener: listener, mask: mask & ~listener.mask);
    listener.mask = mask;
  }

  /// Replaces what the source reports with [state] until it is called with
  /// `null`, which forgets the values of the override and reads the
  /// followed topics again.
  void debugOverride(DeviceState? state) {
    if (state != null) {
      _override = state;
      _resetListeners();
      _state = null;
      _publish(state);
      return;
    }
    if (_override == null) return;
    _override = null;
    _forget();
  }

  /// Forgets every value and the override, then reads the followed topics
  /// again, for the tests.
  void debugReset() {
    _override = null;
    _forget();
  }

  /// Stops following everything and drops every listener. The hub does
  /// nothing afterwards.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _users.fillRange(0, _users.length, 0);
    _listeners.fillRange(0, _listeners.length, const []);
    if (_followedMask == 0) return;
    _followedMask = 0;
    _followed = const {};
    unawaited(
      _source
          .listen(topics: const {}, onChange: (_) {})
          .timeout(callTimeout)
          .catchError(
            (Object error, StackTrace stack) =>
                reportDaemonError(error: error, stack: stack, context: 'while stopping the device'),
          ),
    );
  }

  void _forget() {
    _knownMask = 0;
    _publish(null);
    _resetListeners();
    _isFullReadNeeded = true;
    _scheduleSync();
  }

  /// Tells every listener, once, that the values are forgotten.
  void _resetListeners() {
    final change = ++_changeCount;
    for (final bucket in _listeners) {
      for (final listener in bucket) {
        if (listener.lastChange == change) continue;
        listener.lastChange = change;
        listener.onReset?.call();
      }
    }
  }

  void _fileListener({required TopicListener listener, required int mask}) {
    for (final topic in DaemonTopic.values) {
      if (mask & topic.bit == 0) continue;
      _listeners[topic.index] = [..._listeners[topic.index], listener];
    }
  }

  void _unfileListener({required TopicListener listener, required int mask}) {
    for (final topic in DaemonTopic.values) {
      if (mask & topic.bit == 0) continue;
      _listeners[topic.index] = [
        for (final filed in _listeners[topic.index])
          if (!identical(filed, listener)) filed,
      ];
    }
  }

  /// Plans one sync after the changes of this turn, however many there
  /// are.
  void _scheduleSync() {
    if (_isSyncQueued || _isDisposed) return;
    _isSyncQueued = true;
    _pendingSync = _pendingSync.then((_) {
      _isSyncQueued = false;
      return _sync();
    });
  }

  int get _wantedMask {
    var mask = 0;
    for (var index = 0; index < _users.length; index++) {
      if (_users[index] > 0) mask |= 1 << index;
    }
    return mask;
  }

  /// Follows the topics that have a user. On a failure, reported, the
  /// followed set stays as it was so that the next change tries again.
  Future<void> _sync() async {
    if (_override != null || _isDisposed) return;
    final wanted = _wantedMask;
    final isFullReadNeeded = _isFullReadNeeded;
    if (wanted == _followedMask && !isFullReadNeeded) return;
    _isFullReadNeeded = false;
    final previous = _followedMask;
    _setFollowed(wanted);
    _knownMask &= wanted;
    try {
      await _source.listen(topics: _followed, onChange: _onSourceChange).timeout(callTimeout);
    } on Object catch (error, stack) {
      _setFollowed(previous);
      _isFullReadNeeded = isFullReadNeeded;
      reportDaemonError(error: error, stack: stack, context: 'while changing the topics the device follows');
      return;
    }
    if (_override != null || _isDisposed) return;
    final state = _state;
    if (wanted == 0 || state == null) {
      _publish(null);
    } else {
      _publish(restrictToMask(state: state, mask: wanted));
    }
    final added = isFullReadNeeded ? wanted : wanted & ~previous;
    if (added != 0) unawaited(_publishAdded(added));
  }

  void _setFollowed(int mask) {
    _followedMask = mask;
    _followed = Set.unmodifiable(topicsOf(mask));
  }

  /// Reads the topics just [added] and publishes them with the values the
  /// pushes brought meanwhile, outside the chain of syncs so that a slow
  /// read never holds back the next change of the followed set.
  Future<void> _publishAdded(int added) async {
    final pushesBefore = _pushCount;
    final DeviceState? fresh;
    try {
      fresh = await _source.read(topicsOf(added)).timeout(callTimeout);
    } on Object catch (error, stack) {
      reportDaemonError(error: error, stack: stack, context: 'while reading the topics the device starts following');
      return;
    }
    final stillAdded = added & _followedMask;
    if (fresh == null || stillAdded == 0) return;
    if (_override != null || _isDisposed) return;
    final read = restrictToMask(state: fresh, mask: stillAdded);
    final known = _state;
    final DeviceState merged;
    if (known == null) {
      merged = read;
    } else if (_pushCount != pushesBefore) {
      merged = known.mergedWith(read);
    } else {
      merged = read.mergedWith(known);
    }
    _knownMask |= stillAdded;
    _publish(restrictToMask(state: merged, mask: _followedMask));
  }

  void _onSourceChange(DeviceState state) {
    if (_override != null || _isDisposed || _followedMask == 0) return;
    _pushCount++;
    _knownMask |= presentMask(state) & _followedMask;
    _publish(restrictToMask(state: state, mask: _followedMask));
  }

  void _publish(DeviceState? next) {
    final previous = _state;
    if (next == previous) return;
    final changed = changedMask(previous: previous, next: next);
    _state = next;
    if (changed == 0) return;
    final change = ++_changeCount;
    for (final topic in DaemonTopic.values) {
      if (changed & topic.bit == 0) continue;
      for (final listener in _listeners[topic.index]) {
        if (listener.lastChange == change) continue;
        listener.lastChange = change;
        try {
          listener.onChanged(next, changed);
        } on Object catch (error, stack) {
          reportDaemonError(error: error, stack: stack, context: 'while telling a listener about the device');
        }
      }
    }
  }
}
