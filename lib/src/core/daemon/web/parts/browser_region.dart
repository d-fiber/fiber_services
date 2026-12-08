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

import 'dart:js_interop';

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/settings/device_region.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_event.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_globals.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_part.dart';
import 'package:fiber_services/src/core/daemon/web/reads/browser_region.dart';
import 'package:flutter/foundation.dart';

/// The time zone and the units of the browser, read once and again each
/// time the tab is shown while watched, since a browser sends no event
/// when the time zone changes.
@internal
final class BrowserRegion extends BrowserPart<DeviceRegion> {
  late final JSFunction _visibilityListener = _onVisibilityChange.toJS;
  bool _isWatched = false;
  DeviceRegion? _value;

  /// The region, reported to [onChanged] when it changes while watched.
  BrowserRegion(super.onChanged);

  @override
  DaemonTopic get topic => DaemonTopic.region;

  /// The region last read, read now the first time.
  @override
  DeviceRegion get value => _value ??= readBrowserRegion();

  @override
  Future<void> refresh() async => _value = readBrowserRegion();

  @override
  void watch(bool isWatched) {
    if (isWatched == _isWatched) return;
    _isWatched = isWatched;
    if (isWatched) {
      browserDocument.addEventListener(
        event: BrowserEvent.visibilityChange,
        listener: _visibilityListener,
      );
    } else {
      browserDocument.removeEventListener(
        event: BrowserEvent.visibilityChange,
        listener: _visibilityListener,
      );
    }
  }

  void _onVisibilityChange(JSAny? _) {
    if (!browserDocument.isVisible) return;
    final before = _value;
    _value = readBrowserRegion();
    if (_isWatched && _value != before) onChanged();
  }
}
