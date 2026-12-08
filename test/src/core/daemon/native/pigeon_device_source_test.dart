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
import 'package:fiber_services/src/core/daemon/native/bridge/lifecycle.g.dart';
import 'package:fiber_services/src/core/daemon/native/pigeon_device_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _prefix = 'dev.flutter.pigeon.daemon';

final BatteryMessage _battery = BatteryMessage(
  level: 120,
  state: BatteryStateMessage.charging,
  isPowerSaving: true,
);

final IdentityMessage _identity = IdentityMessage(
  app: AppMessage(
    name: 'Demo',
    packageName: 'dev.caleb.demo',
    version: '1.0.0',
    buildNumber: '1',
  ),
  hardware: HardwareMessage(osName: 'Android', osVersion: '14'),
);

/// Answers the identity and battery bridges like the native code,
/// recording the calls.
List<String> _fakeNative(WidgetTester tester) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  void answer({
    required String channel,
    required Object? reply,
    required MessageCodec<Object?> codec,
  }) {
    messenger.setMockMessageHandler('$_prefix.$channel', (message) async {
      calls.add(channel);
      return codec.encodeMessage(<Object?>[reply]);
    });
    addTearDown(
      () => messenger.setMockMessageHandler('$_prefix.$channel', null),
    );
  }

  answer(
    channel: 'IdentityHostApi.read',
    reply: _identity,
    codec: IdentityHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'BatteryHostApi.read',
    reply: _battery,
    codec: BatteryHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'BatteryHostApi.listen',
    reply: _battery,
    codec: BatteryHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'LifecycleHostApi.reset',
    reply: null,
    codec: LifecycleHostApi.pigeonChannelCodec,
  );
  return calls;
}

/// Answers [channels] like an app without the native code: no plugin
/// replies, so the message comes back empty.
void _withoutNative({
  required WidgetTester tester,
  required List<String> channels,
}) {
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final channel in channels) {
    messenger.setMockMessageHandler(
      '$_prefix.$channel',
      (message) async => null,
    );
    addTearDown(
      () => messenger.setMockMessageHandler('$_prefix.$channel', null),
    );
  }
}

void main() {
  testWidgets('reads only the parts asked, clamping the battery level', (
    tester,
  ) async {
    // Arrange
    _fakeNative(tester);
    final source = PigeonDeviceSource();

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state?.battery?.level, 100);
    expect(state?.battery?.state, BatteryState.charging);
    expect(state?.network, isNull);
    expect(state?.app.name, 'Demo');
  });

  testWidgets('without the native code, read returns null', (tester) async {
    // Arrange
    _withoutNative(
      tester: tester,
      channels: ['IdentityHostApi.read', 'NetworkHostApi.read'],
    );
    final source = PigeonDeviceSource();

    // Act
    final state = await source.read({DaemonTopic.network});

    // Assert
    expect(state, isNull);
  });

  testWidgets('listen starts and stops only the parts that change', (
    tester,
  ) async {
    // Arrange
    final calls = _fakeNative(tester);
    final source = PigeonDeviceSource();

    // Act
    await source.listen(topics: {DaemonTopic.battery}, onChange: (_) {});
    await source.listen(topics: {DaemonTopic.battery}, onChange: (_) {});
    await source.listen(topics: {}, onChange: (_) {});

    // Assert
    expect(
      calls.where((call) => call == 'BatteryHostApi.listen'),
      hasLength(2),
    );
  });

  testWidgets('forwards a change of a watched part', (tester) async {
    // Arrange
    _fakeNative(tester);
    final source = PigeonDeviceSource();
    await source.read({DaemonTopic.battery});
    final received = <DeviceState>[];
    await source.listen(topics: {DaemonTopic.battery}, onChange: received.add);

    // Act
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      '$_prefix.BatteryFlutterApi.changed',
      BatteryFlutterApi.pigeonChannelCodec.encodeMessage(<Object?>[_battery]),
      (_) {},
    );

    // Assert
    expect(received.single.battery?.isPowerSaving, isTrue);
  });
}
