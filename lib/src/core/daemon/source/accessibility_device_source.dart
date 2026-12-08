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

import 'dart:ui';

import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:fiber_services/src/core/daemon/model/identity/app_info.dart';
import 'package:fiber_services/src/core/daemon/model/identity/device_hardware.dart';
import 'package:fiber_services/src/core/daemon/model/settings/device_accessibility.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The accessibility settings, as Flutter already knows them.
///
/// It only answers [DaemonTopic.accessibility]. Phones report every setting,
/// browsers the text size only, desktops have no such source.
@internal
sealed class AccessibilityDeviceSource
    with WidgetsBindingObserver
    implements DeviceSource {
  ValueChanged<DeviceState>? _onChange;
  bool _isObserving = false;

  /// The settings of a phone: every one of them.
  factory AccessibilityDeviceSource.phone() = _PhoneAccessibilitySource;

  /// The settings of a browser: the text size only, the others `null`.
  factory AccessibilityDeviceSource.web() = _WebAccessibilitySource;

  AccessibilityDeviceSource._();

  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async => _stateWith(
    topics.contains(DaemonTopic.accessibility) ? _settings() : null,
  );

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    _onChange = onChange;
    final isWanted = topics.contains(DaemonTopic.accessibility);
    if (isWanted == _isObserving) return;
    _isObserving = isWanted;
    final binding = WidgetsFlutterBinding.ensureInitialized();
    if (isWanted) {
      binding.addObserver(this);
    } else {
      binding.removeObserver(this);
    }
  }

  @override
  void didChangeAccessibilityFeatures() => _report();

  @override
  void didChangeTextScaleFactor() => _report();

  /// The settings this source reports, out of [features] and [textScale].
  @protected
  DeviceAccessibility settingsOf({
    required AccessibilityFeatures features,
    required double textScale,
  });

  void _report() {
    if (_isObserving) {
      _onChange?.call(_stateWith(_settings()));
    }
  }

  /// The current settings, with the text size rounded to 0.05, read through
  /// the binding when there is one, so that a widget test can set them.
  /// Reading never creates the binding.
  DeviceAccessibility _settings() {
    final dispatcher = _platformDispatcher();
    return settingsOf(
      features: dispatcher.accessibilityFeatures,
      textScale: (dispatcher.textScaleFactor * 20).round() / 20,
    );
  }

  /// The dispatcher of the binding, or the one of the engine before the
  /// binding exists.
  static PlatformDispatcher _platformDispatcher() {
    try {
      return WidgetsBinding.instance.platformDispatcher;
    } on Object {
      return PlatformDispatcher.instance;
    }
  }

  /// A state holding only [accessibility].
  static DeviceState _stateWith(DeviceAccessibility? accessibility) =>
      DeviceState(
        accessibility: accessibility,
        app: AppInfo.unknown,
        hardware: DeviceHardware.unknown,
      );
}

/// The accessibility settings of Android and iOS, every one of them.
final class _PhoneAccessibilitySource extends AccessibilityDeviceSource {
  _PhoneAccessibilitySource() : super._();

  @override
  DeviceAccessibility settingsOf({
    required AccessibilityFeatures features,
    required double textScale,
  }) => DeviceAccessibility(
    isScreenReaderOn: features.accessibleNavigation,
    isBoldText: features.boldText,
    isHighContrast: features.highContrast,
    isReduceMotion: features.reduceMotion || features.disableAnimations,
    isInvertColors: features.invertColors,
    textScale: textScale,
  );
}

/// The accessibility settings of a browser: the text size only.
final class _WebAccessibilitySource extends AccessibilityDeviceSource {
  _WebAccessibilitySource() : super._();

  @override
  DeviceAccessibility settingsOf({
    required AccessibilityFeatures features,
    required double textScale,
  }) => DeviceAccessibility(
    isScreenReaderOn: null,
    isBoldText: null,
    isHighContrast: null,
    isReduceMotion: null,
    isInvertColors: null,
    textScale: textScale,
  );
}
