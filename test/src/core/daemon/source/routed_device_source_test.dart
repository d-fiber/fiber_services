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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/source/routed_device_source.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/daemon/fake_device_source.dart';

const DeviceAccessibility _accessibility = DeviceAccessibility(
  isScreenReaderOn: true,
  isBoldText: false,
  isHighContrast: false,
  isReduceMotion: false,
  isInvertColors: false,
  textScale: 1,
);

void main() {
  test('each topic is asked to the source that knows it', () async {
    // Arrange
    final platform = FakeDeviceSource();
    final flutter = FakeDeviceSource();
    final source = RoutedDeviceSource(
      platform: platform,
      routes: {DaemonTopic.accessibility: flutter},
    );

    // Act
    await source.listen(
      topics: {DaemonTopic.battery, DaemonTopic.accessibility},
      onChange: (_) {},
    );

    // Assert
    expect(platform.listened.single, {DaemonTopic.battery});
    expect(flutter.listened.single, {DaemonTopic.accessibility});
  });

  test('a read joins the answers of every source', () async {
    // Arrange
    final platform = FakeDeviceSource();
    final flutter = FakeDeviceSource()
      ..device = const DeviceState(
        accessibility: _accessibility,
        app: AppInfo.unknown,
        hardware: DeviceHardware.unknown,
      );
    final source = RoutedDeviceSource(
      platform: platform,
      routes: {DaemonTopic.accessibility: flutter},
    );

    // Act
    final state = await source.read({
      DaemonTopic.battery,
      DaemonTopic.accessibility,
    });

    // Assert
    expect(state?.battery?.level, 50);
    expect(state?.accessibility, _accessibility);
    expect(state?.app, fakeApp);
  });

  test('a change of one source is reported with the others', () async {
    // Arrange
    final platform = FakeDeviceSource();
    final flutter = FakeDeviceSource();
    final source = RoutedDeviceSource(
      platform: platform,
      routes: {DaemonTopic.accessibility: flutter},
    );
    final received = <DeviceState>[];
    await source.listen(
      topics: {DaemonTopic.battery, DaemonTopic.accessibility},
      onChange: received.add,
    );
    platform.emit(fakeDevice(40));

    // Act
    flutter.emit(
      const DeviceState(
        accessibility: _accessibility,
        app: AppInfo.unknown,
        hardware: DeviceHardware.unknown,
      ),
    );

    // Assert
    expect(received.last.battery?.level, 40);
    expect(received.last.accessibility, _accessibility);
  });
}
