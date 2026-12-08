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

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:fiber_services/src/core/daemon/report_daemon_error.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';

/// Sends each topic to the source that knows it, and joins their answers.
///
/// Most topics come from the platform; a few, like the accessibility
/// settings, from Flutter itself. A source that fails is reported and the
/// others carry on, so the accessibility settings never stop the network.
@internal
final class RoutedDeviceSource implements DeviceSource {
  final DeviceSource _platform;
  final Map<DaemonTopic, DeviceSource> _routes;

  /// Every source once, the platform first.
  final List<DeviceSource> _sources;

  /// The last state of each source, so a change of one is reported with the
  /// values of the others.
  final Map<DeviceSource, DeviceState> _latest = {};

  /// A source asking [routes] for their topics and [platform] for the
  /// others.
  RoutedDeviceSource({
    required DeviceSource platform,
    required Map<DaemonTopic, DeviceSource> routes,
  }) : _platform = platform,
       _routes = routes,
       _sources = List.unmodifiable({platform, ...routes.values});

  /// Reads [topics] from the sources that know them.
  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    final states = await Future.wait([
      for (final source in _sources) _readFrom(source: source, topics: topics),
    ]);
    return _merge(states.nonNulls);
  }

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    await Future.wait([
      for (final source in _sources)
        _listenTo(source: source, topics: topics, onChange: onChange),
    ]);
  }

  /// Watches on [source] the topics of [topics] it answers, reporting a
  /// failure instead of throwing it.
  Future<void> _listenTo({
    required DeviceSource source,
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    try {
      await source.listen(
        topics: _topicsOf(source: source, topics: topics),
        onChange: (state) {
          _latest[source] = state;
          final merged = _merge(_latest.values);
          if (merged != null) onChange(merged);
        },
      );
    } on Object catch (error, stack) {
      reportDaemonError(
        error: error,
        stack: stack,
        context: 'while changing the topics one source of the device watches',
      );
    }
  }

  /// Reads from [source] the topics of [topics] it answers, and keeps its
  /// answer over what it knew.
  Future<DeviceState?> _readFrom({
    required DeviceSource source,
    required Set<DaemonTopic> topics,
  }) async {
    final state = await source.read(_topicsOf(source: source, topics: topics));
    if (state != null) {
      final known = _latest[source];
      _latest[source] = known == null ? state : state.mergedWith(known);
    }
    return state;
  }

  /// The topics of [topics] that [source] answers.
  Set<DaemonTopic> _topicsOf({
    required DeviceSource source,
    required Set<DaemonTopic> topics,
  }) =>
      topics.where((topic) => (_routes[topic] ?? _platform) == source).toSet();

  /// The states of every source joined in one, `null` without any.
  static DeviceState? _merge(Iterable<DeviceState> states) => states.isEmpty
      ? null
      : states.reduce((joined, next) => joined.mergedWith(next));
}
