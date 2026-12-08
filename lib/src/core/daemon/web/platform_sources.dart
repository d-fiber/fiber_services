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
import 'package:fiber_services/src/core/daemon/network/network_control.dart';
import 'package:fiber_services/src/core/daemon/source/accessibility_device_source.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:fiber_services/src/core/daemon/source/event_source.dart';
import 'package:fiber_services/src/core/daemon/source/routed_device_source.dart';
import 'package:fiber_services/src/core/daemon/web/browser_device_source.dart';
import 'package:fiber_services/src/core/daemon/web/events/browser_wake_source.dart';
import 'package:flutter/foundation.dart';

/// The browser, shared by the source of the device and the control of the
/// network checks.
final BrowserDeviceSource _browser = BrowserDeviceSource();

/// The source of the web: the browser, and Flutter for the text size.
@internal
DeviceSource createDeviceSource() => RoutedDeviceSource(
  platform: _browser,
  routes: {DaemonTopic.accessibility: AccessibilityDeviceSource.web()},
);

/// The network checks of the web, run by the browser.
@internal
NetworkControl createNetworkControl() => _browser;

/// The shakes of the web: none, a browser has no shake detection.
@internal
EventSource createShakeSource() => silentEvents;

/// The changes of the clock of the web: none.
@internal
EventSource createClockSource() => silentEvents;

/// The wake-ups of the web: a page restored from the back-forward cache or
/// resumed after the browser froze it.
@internal
EventSource createWakeSource() => BrowserWakeSource().events;
