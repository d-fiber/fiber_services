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
import 'package:fiber_services/src/core/daemon/native/events/clock_event_source.dart';
import 'package:fiber_services/src/core/daemon/native/events/shake_event_source.dart';
import 'package:fiber_services/src/core/daemon/native/events/wake_event_source.dart';
import 'package:fiber_services/src/core/daemon/native/pigeon_device_source.dart';
import 'package:fiber_services/src/core/daemon/network/network_control.dart';
import 'package:fiber_services/src/core/daemon/source/accessibility_device_source.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:fiber_services/src/core/daemon/source/event_source.dart';
import 'package:fiber_services/src/core/daemon/source/routed_device_source.dart';
import 'package:flutter/foundation.dart';

/// The native code of this platform, shared by the source of the device
/// and the control of the network checks.
final PigeonDeviceSource _native = PigeonDeviceSource();

/// The source of this platform: the native code, and Flutter for the
/// accessibility settings of a phone.
@internal
DeviceSource createDeviceSource() => RoutedDeviceSource(
  platform: _native,
  routes: {
    if (_isPhone) DaemonTopic.accessibility: AccessibilityDeviceSource.phone(),
  },
);

/// The network checks of this platform, run by the native code.
@internal
NetworkControl createNetworkControl() => _native;

/// The shakes of this platform: detected by the native code on Android and
/// iOS, none on a desktop.
@internal
EventSource createShakeSource() =>
    _isPhone ? ShakeEventSource().events : silentEvents;

/// The changes of the clock of this platform: reported by the native code
/// on Android and iOS, none on a desktop.
@internal
EventSource createClockSource() =>
    _isPhone ? ClockEventSource().events : silentEvents;

/// The wake-ups of this platform: reported by the native code on macOS,
/// Windows and Linux, none on a phone.
@internal
EventSource createWakeSource() =>
    _isPhone ? silentEvents : WakeEventSource().events;

/// Whether this platform is a phone: Android or iOS.
bool get _isPhone =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;
