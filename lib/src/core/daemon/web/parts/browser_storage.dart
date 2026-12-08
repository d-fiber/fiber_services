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
import 'dart:js_interop';

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/resources/device_storage.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_event.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_globals.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_part.dart';
import 'package:flutter/foundation.dart';

/// The storage quota of the site, which is not the free space of the disk:
/// the browser grants each site a share of it.
///
/// While watched, it is read at once, then every [period] while the tab is
/// shown, and again each time the tab is shown; only a change is reported.
@internal
final class BrowserStorage extends BrowserPart<DeviceStorage> {
  /// How often the storage estimate is read again while watched and shown.
  static const Duration period = Duration(seconds: 60);
  late final JSFunction _visibilityListener = _onVisibilityChange.toJS;
  bool _isWatched = false;

  /// The timer that reads the storage again, `null` while not watched or
  /// hidden.
  Timer? _timer;
  DeviceStorage? _value;

  /// The storage, reported to [onChanged] when it changes while watched.
  BrowserStorage(super.onChanged);

  @override
  DaemonTopic get topic => DaemonTopic.storage;

  /// The last storage estimate, `null` before the first one or when the
  /// browser cannot give it.
  @override
  DeviceStorage? get value => _value;

  @override
  Future<void> refresh() async => _value = await _readStorage();

  @override
  void watch(bool isWatched) {
    if (isWatched == _isWatched) return;
    _isWatched = isWatched;
    if (!isWatched) {
      browserDocument.removeEventListener(
        event: BrowserEvent.visibilityChange,
        listener: _visibilityListener,
      );
      _stopTimer();
      return;
    }
    browserDocument.addEventListener(
      event: BrowserEvent.visibilityChange,
      listener: _visibilityListener,
    );
    unawaited(_refreshAndReport());
    if (browserDocument.isVisible) _startTimer();
  }

  void _onVisibilityChange(JSAny? _) {
    if (!browserDocument.isVisible) {
      _stopTimer();
      return;
    }
    unawaited(_refreshAndReport());
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(period, (_) => unawaited(_refreshAndReport()));
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _refreshAndReport() async {
    final before = _value;
    await refresh();
    if (_isWatched && _value != before) onChanged();
  }

  /// The storage quota of the site and what is left of it, `null` when the
  /// browser does not give it (private browsing, for instance).
  static Future<DeviceStorage?> _readStorage() async {
    final storage = browserNavigator.storage;
    if (storage == null) return null;
    try {
      final estimate = await storage.estimate().toDart;
      final quota = estimate.quota;
      if (quota == null || !quota.isFinite) return null;
      return DeviceStorage.rounded(
        totalBytes: quota.round(),
        freeBytes: (quota - (estimate.usage ?? 0)).round(),
      );
    } on Object {
      return null;
    }
  }
}
