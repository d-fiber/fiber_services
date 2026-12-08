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
import 'package:fiber_services/src/core/daemon/model/identity/app_info.dart';
import 'package:fiber_services/src/core/daemon/model/identity/device_hardware.dart';
import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:fiber_services/src/core/daemon/network/network_control.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_network.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_part.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_region.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_storage.dart';
import 'package:fiber_services/src/core/daemon/web/reads/browser_app.dart';
import 'package:flutter/foundation.dart';

/// Reads the device from the browser: the network, the storage quota of the
/// site, the time zone and the app.
///
/// It only uses what every major browser offers without a permission
/// prompt, so the web reports no battery and no hardware. A part is
/// created the first time its topic is read or watched.
@internal
final class BrowserDeviceSource implements DeviceSource, NetworkControl {
  late final BrowserNetwork _network = BrowserNetwork(_report);
  late final BrowserStorage _storage = BrowserStorage(_report);
  late final BrowserRegion _region = BrowserRegion(_report);
  final BrowserAppReader _appReader = BrowserAppReader();
  final Set<DaemonTopic> _created = {};

  /// The app described by `version.json`, `null` before it is fetched or
  /// when the server does not serve it.
  AppInfo? _app;
  Set<DaemonTopic> _topics = const {};
  ValueChanged<DeviceState>? _onChange;

  /// A source reading every part from the browser.
  BrowserDeviceSource();

  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    await Future.wait([
      _fetchApp(),
      for (final topic in topics)
        if (_partOf(topic) case final part?) part.refresh(),
    ]);
    return _snapshot(topics);
  }

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    _topics = topics;
    _onChange = onChange;
    for (final topic in {...topics, ..._created}) {
      _partOf(topic)?.watch(topics.contains(topic));
    }
    await _fetchApp();
  }

  @override
  Future<void> setProbeUrl(Uri? url) async => _network.probeUrl = url;

  @override
  Future<DeviceNetwork?> revalidate() => _network.revalidate();

  @override
  Future<void> confirm() async => _network.confirm();

  void _report() {
    if (_topics.isNotEmpty) _onChange?.call(_snapshot(_topics));
  }

  Future<void> _fetchApp() async => _app ??= await _appReader.read();

  /// The part of [topic], created on first use; `null` for a topic the
  /// browser does not report.
  BrowserPart<Object>? _partOf(DaemonTopic topic) {
    final BrowserPart<Object> part;
    switch (topic) {
      case DaemonTopic.network:
        part = _network;
      case DaemonTopic.storage:
        part = _storage;
      case DaemonTopic.region:
        part = _region;
      default:
        return null;
    }
    _created.add(topic);
    return part;
  }

  DeviceState _snapshot(Set<DaemonTopic> topics) => DeviceState(
    network: topics.contains(DaemonTopic.network) ? _network.value : null,
    storage: topics.contains(DaemonTopic.storage) ? _storage.value : null,
    region: topics.contains(DaemonTopic.region) ? _region.value : null,
    app: _app ?? AppInfo.unknown,
    hardware: DeviceHardware.unknown,
  );
}
