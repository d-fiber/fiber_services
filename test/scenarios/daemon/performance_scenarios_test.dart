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

@TestOn('vm')
library;

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/battery.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/identity.g.dart';
import 'package:fiber_services/src/core/daemon/native/pigeon_device_source.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/daemon/fake_device_source.dart';
import '../../support/daemon/fake_messenger.dart';

const Duration _budget = Duration(seconds: 5);

FakeMessenger _native() => FakeMessenger()
  ..answer(
    channel: 'IdentityHostApi.read',
    value: IdentityMessage(
      app: AppMessage(
        name: 'Demo',
        packageName: 'dev.caleb.demo',
        version: '1.0.0',
        buildNumber: '1',
      ),
      hardware: HardwareMessage(osName: 'Android', osVersion: '14'),
    ),
    codec: IdentityHostApi.pigeonChannelCodec,
  )
  ..answer(
    channel: 'BatteryHostApi.read',
    value: BatteryMessage(
      level: 100,
      state: BatteryStateMessage.full,
      isPowerSaving: false,
    ),
    codec: BatteryHostApi.pigeonChannelCodec,
  )
  ..answer(
    channel: 'BatteryHostApi.listen',
    value: null,
    codec: BatteryHostApi.pigeonChannelCodec,
  );

void _noop() {}

void main() {
  test('10000 changes of a source reach a part within budget', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    var count = 0;
    daemon.battery.stream.listen((_) => count++);
    await pumpEventQueue();
    count = 0;
    final watch = Stopwatch()..start();

    // Act
    for (var step = 0; step < 10000; step++) {
      source.emit(fakeDevice(step.isEven ? 10 : 11));
    }
    await pumpEventQueue();
    watch.stop();

    // Assert
    expect(count, 10000);
    expect(watch.elapsed, lessThan(_budget));
  });

  test('10000 native messages reach a part within budget', () async {
    // Arrange
    final messenger = _native();
    final daemon = Daemon.withSource(source: PigeonDeviceSource(messenger));
    var count = 0;
    daemon.battery.stream.listen((_) => count++);
    await pumpEventQueue();
    count = 0;
    final watch = Stopwatch()..start();

    // Act
    for (var step = 0; step < 10000; step++) {
      await messenger.deliver(
        channel: 'BatteryFlutterApi.changed',
        message: <Object?>[
          BatteryMessage(
            level: step % 100,
            state: BatteryStateMessage.discharging,
            isPowerSaving: false,
          ),
        ],
        codec: BatteryFlutterApi.pigeonChannelCodec,
      );
    }
    await pumpEventQueue();
    watch.stop();

    // Assert
    expect(count, 10000);
    expect(watch.elapsed, lessThan(_budget));
  });

  test('2000 listen and cancel cycles end asleep within budget', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final watch = Stopwatch()..start();

    // Act
    for (var step = 0; step < 2000; step++) {
      await daemon.battery.stream.listen((_) {}).cancel();
    }
    await pumpEventQueue();
    watch.stop();

    // Assert
    expect(daemon.watchedTopics, isEmpty);
    expect(source.listened.length, lessThanOrEqualTo(4000));
    expect(watch.elapsed, lessThan(_budget));
  });

  test('10000 subscriptions cancelled leave no listener behind', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    var calls = 0;
    for (var step = 0; step < 10000; step++) {
      daemon
          .watch(topics: {DaemonTopic.battery}, onChange: () => calls++)
          .cancel();
    }
    daemon.watch(topics: {DaemonTopic.battery}, onChange: _noop);
    await pumpEventQueue();
    final watch = Stopwatch()..start();

    // Act
    for (var step = 0; step < 1000; step++) {
      source.emit(fakeDevice(step.isEven ? 10 : 11));
    }
    watch.stop();

    // Assert
    expect(calls, 0);
    expect(watch.elapsed, lessThan(_budget));
  });
}
