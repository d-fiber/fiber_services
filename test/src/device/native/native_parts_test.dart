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
import 'package:fiber_services/gen/bridge/daemon/access.g.dart';
import 'package:fiber_services/gen/bridge/daemon/cpu.g.dart';
import 'package:fiber_services/gen/bridge/daemon/data_saver.g.dart';
import 'package:fiber_services/gen/bridge/daemon/hdr.g.dart';
import 'package:fiber_services/gen/bridge/daemon/identity.g.dart';
import 'package:fiber_services/gen/bridge/daemon/memory.g.dart';
import 'package:fiber_services/gen/bridge/daemon/network.g.dart';
import 'package:fiber_services/gen/bridge/daemon/peripherals.g.dart';
import 'package:fiber_services/gen/bridge/daemon/thermal.g.dart';
import 'package:fiber_services/src/device/native/pigeon_device_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _prefix = 'dev.flutter.pigeon.daemon';

final IdentityMessage _identity = IdentityMessage(
  app: AppMessage(name: 'Demo', packageName: 'dev.caleb.demo', version: '1.0.0', buildNumber: '1'),
  hardware: HardwareMessage(osName: 'Android', osVersion: '14'),
);

/// Answers the read of the identity and of each part like the native code.
void _fakeNative(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  void answer({required String channel, required Object? reply, required MessageCodec<Object?> codec}) {
    messenger.setMockMessageHandler('$_prefix.$channel', (message) async => codec.encodeMessage(<Object?>[reply]));
    addTearDown(() => messenger.setMockMessageHandler('$_prefix.$channel', null));
  }

  answer(channel: 'IdentityHostApi.read', reply: _identity, codec: IdentityHostApi.pigeonChannelCodec);
  answer(
    channel: 'ThermalHostApi.read',
    reply: ThermalMessage(state: ThermalStateMessage.serious),
    codec: ThermalHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'PeripheralsHostApi.read',
    reply: PeripheralsMessage(hasKeyboard: true, hasMouse: false, hasGamepad: true),
    codec: PeripheralsHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'NetworkHostApi.read',
    reply: NetworkMessage(
      kind: NetworkKindMessage.wifi,
      reachability: NetworkReachabilityMessage.online,
      transports: 1 | 8,
      isMetered: false,
      isConstrained: false,
      linkDownstreamKbps: 5000,
    ),
    codec: NetworkHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'AccessHostApi.read',
    reply: AccessMessage(notificationsEnabled: true, hasPasscode: false),
    codec: AccessHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'CpuHostApi.read',
    reply: CpuMessage(cores: 8, model: 'M2', architecture: CpuArchitectureMessage.arm64, load: 0.25),
    codec: CpuHostApi.pigeonChannelCodec,
  );
  answer(
    channel: 'MemoryHostApi.read',
    reply: MemoryMessage(totalBytes: 8 << 30, availableBytes: 2 << 30, pressure: MemoryPressureMessage.warning),
    codec: MemoryHostApi.pigeonChannelCodec,
  );
  answer(channel: 'HdrHostApi.read', reply: true, codec: HdrHostApi.pigeonChannelCodec);
  answer(channel: 'DataSaverHostApi.read', reply: true, codec: DataSaverHostApi.pigeonChannelCodec);
}

void main() {
  testWidgets('reads each part the native code sends into its model', (tester) async {
    // Arrange
    _fakeNative(tester);
    final source = PigeonDeviceSource();

    // Act
    final state = await source.read({
      DaemonTopic.thermal,
      DaemonTopic.peripherals,
      DaemonTopic.network,
      DaemonTopic.access,
      DaemonTopic.cpu,
      DaemonTopic.memory,
      DaemonTopic.hdr,
      DaemonTopic.dataSaver,
    });

    // Assert
    expect(state?.thermal, ThermalState.serious);
    expect(state?.peripherals?.isKeyboardConnected, isTrue);
    expect(state?.peripherals?.isGamepadConnected, isTrue);
    expect(state?.network?.kind, NetworkKind.wifi);
    expect(state?.network?.reachability, NetworkReachability.online);
    expect(state?.network?.transports, {NetworkTransport.wifi, NetworkTransport.vpn});
    expect(state?.network?.quality.downlinkKbps, 5000);
    expect(state?.access?.isNotificationEnabled, isTrue);
    expect(state?.access?.isPasscodeSet, isFalse);
    expect(state?.cpu?.cores, 8);
    expect(state?.cpu?.architecture, CpuArchitecture.arm64);
    expect(state?.memory?.pressure, MemoryPressure.warning);
    expect(state?.isHdrOn, isTrue);
    expect(state?.isDataSaverOn, isTrue);
  });
}
