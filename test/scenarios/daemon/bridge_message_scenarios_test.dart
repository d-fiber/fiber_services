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

import 'dart:async';
import 'dart:typed_data';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_hub.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/battery.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/identity.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/network.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/storage.g.dart';
import 'package:fiber_services/src/core/daemon/native/pigeon_device_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/daemon/fake_messenger.dart';

final IdentityMessage _identity = IdentityMessage(
  app: AppMessage(
    name: 'Demo',
    packageName: 'dev.caleb.demo',
    version: '1.0.0',
    buildNumber: '1',
  ),
  hardware: HardwareMessage(osName: 'Android', osVersion: '14'),
);

BatteryMessage _battery(int? level) => BatteryMessage(
  level: level,
  state: BatteryStateMessage.discharging,
  isPowerSaving: false,
);

FakeMessenger _nativeWithIdentity() => FakeMessenger()
  ..answer(
    channel: 'IdentityHostApi.read',
    value: _identity,
    codec: IdentityHostApi.pigeonChannelCodec,
  )
  ..answer(
    channel: 'BatteryHostApi.listen',
    value: null,
    codec: BatteryHostApi.pigeonChannelCodec,
  )
  ..answer(
    channel: 'NetworkHostApi.listen',
    value: null,
    codec: NetworkHostApi.pigeonChannelCodec,
  );

void _answerBattery({
  required FakeMessenger messenger,
  required Object? reply,
}) => messenger.answer(
  channel: 'BatteryHostApi.read',
  value: reply,
  codec: BatteryHostApi.pigeonChannelCodec,
);

void _answerRaw({
  required FakeMessenger messenger,
  required String channel,
  required Object? reply,
}) => messenger.answerWith(
  channel: channel,
  answer: (message) async => const RawCodec().encodeMessage(<Object?>[reply]),
);

Future<ByteData?> _sendBattery({
  required FakeMessenger messenger,
  required Object? message,
}) => messenger.deliver(
  channel: 'BatteryFlutterApi.changed',
  message: <Object?>[message],
  codec: BatteryFlutterApi.pigeonChannelCodec,
);

void main() {
  test('a battery without a level is read as an unknown level', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    _answerBattery(messenger: messenger, reply: _battery(null));
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state?.battery?.level, isNull);
    expect(state?.battery?.isLow, isFalse);
  });

  test('a level above 100 or below 0 is kept between 0 and 100', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    _answerBattery(messenger: messenger, reply: _battery(250));
    final source = PigeonDeviceSource(messenger);
    final high = await source.read({DaemonTopic.battery});
    _answerBattery(messenger: messenger, reply: _battery(-5));

    // Act
    final low = await source.read({DaemonTopic.battery});

    // Assert
    expect(high?.battery?.level, 100);
    expect(low?.battery?.level, 0);
  });

  test('a storage the native code cannot read is null', () async {
    // Arrange
    final messenger = _nativeWithIdentity()
      ..answer(
        channel: 'StorageHostApi.read',
        value: null,
        codec: StorageHostApi.pigeonChannelCodec,
      );
    _answerBattery(messenger: messenger, reply: _battery(80));
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.storage, DaemonTopic.battery});

    // Assert
    expect(state?.storage, isNull);
    expect(state?.battery?.level, 80);
  });

  test('a null answer for a value that cannot be null gives null', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    _answerBattery(messenger: messenger, reply: null);
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state?.battery, isNull);
    expect(state?.app.name, 'Demo');
  });

  test('a platform error of one part leaves the other parts', () async {
    // Arrange
    final messenger = _nativeWithIdentity()
      ..fail(channel: 'BatteryHostApi.read', code: 'unavailable')
      ..answer(
        channel: 'NetworkHostApi.read',
        value: NetworkMessage(
          kind: NetworkKindMessage.wifi,
          reachability: NetworkReachabilityMessage.online,
          transports: 1,
          isMetered: false,
          isConstrained: false,
        ),
        codec: NetworkHostApi.pigeonChannelCodec,
      );
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.battery, DaemonTopic.network});

    // Assert
    expect(state?.battery, isNull);
    expect(state?.network?.kind, NetworkKind.wifi);
  });

  test('a part without native code on this platform is null', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.window});

    // Assert
    expect(state?.window, isNull);
    expect(state?.app.name, 'Demo');
  });

  test('an enum index the Dart side does not know gives null', () async {
    // Arrange
    final errors = collectFlutterErrors();
    final messenger = _nativeWithIdentity();
    _answerRaw(
      messenger: messenger,
      channel: 'BatteryHostApi.read',
      reply: const RawCustom(
        type: 130,
        payload: <Object?>[50, RawCustom(type: 129, payload: 99), false],
      ),
    );
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state?.battery, isNull);
    expect(errors, hasLength(1));
  });

  test('a null field that cannot be null gives null', () async {
    // Arrange
    final errors = collectFlutterErrors();
    final messenger = _nativeWithIdentity();
    _answerRaw(
      messenger: messenger,
      channel: 'BatteryHostApi.read',
      reply: const RawCustom(type: 130, payload: <Object?>[50, null, false]),
    );
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state?.battery, isNull);
    expect(errors, hasLength(1));
  });

  test('a truncated answer gives null', () async {
    // Arrange
    final errors = collectFlutterErrors();
    final messenger = _nativeWithIdentity();
    final whole = BatteryHostApi.pigeonChannelCodec.encodeMessage(<Object?>[
      _battery(50),
    ]);
    messenger.answerWith(
      channel: 'BatteryHostApi.read',
      answer: (message) async => switch (whole) {
        final bytes? => ByteData.sublistView(
          bytes.buffer.asUint8List(),
          0,
          bytes.lengthInBytes ~/ 2,
        ),
        null => null,
      },
    );
    final source = PigeonDeviceSource(messenger);

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state?.battery, isNull);
    expect(errors, hasLength(1));
  });

  test('a change with an unknown enum index is dropped, the next one is '
      'not', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    _answerBattery(messenger: messenger, reply: _battery(50));
    final source = PigeonDeviceSource(messenger);
    final received = <DeviceState>[];
    await source.read({DaemonTopic.battery});
    await source.listen(topics: {DaemonTopic.battery}, onChange: received.add);
    final unknown = const RawCodec().encodeMessage(<Object?>[
      const RawCustom(
        type: 130,
        payload: <Object?>[40, RawCustom(type: 129, payload: 99), false],
      ),
    ]);
    await expectLater(
      messenger.deliverRaw(
        channel: 'BatteryFlutterApi.changed',
        message: unknown,
      ),
      throwsA(isA<RangeError>()),
    );

    // Act
    await _sendBattery(messenger: messenger, message: _battery(30));

    // Assert
    expect(received.map((state) => state.battery?.level), [30]);
  });

  test('a change of a part nobody watches is not reported', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    _answerBattery(messenger: messenger, reply: _battery(50));
    final source = PigeonDeviceSource(messenger);
    final received = <DeviceState>[];
    await source.read({DaemonTopic.battery});
    await source.listen(topics: {DaemonTopic.network}, onChange: received.add);
    await source.listen(topics: {}, onChange: received.add);

    // Act
    await _sendBattery(messenger: messenger, message: _battery(10));

    // Assert
    expect(received, isEmpty);
  });

  test('a change before the bridge is set up has no receiver', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    PigeonDeviceSource(messenger);

    // Act
    final reply = await _sendBattery(
      messenger: messenger,
      message: _battery(10),
    );

    // Assert
    expect(reply, isNull);
    expect(messenger.hasReceiver('BatteryFlutterApi.changed'), isFalse);
  });

  test('the identity is read once, a failure included', () async {
    // Arrange
    final messenger = _nativeWithIdentity()
      ..fail(channel: 'IdentityHostApi.read', code: 'not-ready');
    _answerBattery(messenger: messenger, reply: _battery(50));
    final source = PigeonDeviceSource(messenger);
    final first = await source.read({DaemonTopic.battery});
    messenger.answer(
      channel: 'IdentityHostApi.read',
      value: _identity,
      codec: IdentityHostApi.pigeonChannelCodec,
    );

    // Act
    final second = await source.read({DaemonTopic.battery});

    // Assert
    expect(first, isNull);
    expect(second, isNull);
    expect(
      messenger.sent.where((channel) => channel == 'IdentityHostApi.read'),
      hasLength(1),
    );
  });

  test('a listen refused by the platform does not stop the next one', () async {
    // Arrange
    final messenger = _nativeWithIdentity()
      ..fail(channel: 'BatteryHostApi.listen', code: 'busy');
    final source = PigeonDeviceSource(messenger);
    await source.listen(topics: {DaemonTopic.battery}, onChange: (_) {});
    messenger.answer(
      channel: 'BatteryHostApi.listen',
      value: null,
      codec: BatteryHostApi.pigeonChannelCodec,
    );

    // Act
    await source.listen(topics: {}, onChange: (_) {});

    // Assert
    expect(messenger.arguments['BatteryHostApi.listen'], [
      [false],
    ]);
  });

  test('a read that never answers does not hold back the next watched '
      'topics', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    final pending = Completer<ByteData?>();
    messenger
      ..answerWith(
        channel: 'BatteryHostApi.read',
        answer: (message) => pending.future,
      )
      ..answer(
        channel: 'NetworkHostApi.read',
        value: NetworkMessage(
          kind: NetworkKindMessage.wifi,
          reachability: NetworkReachabilityMessage.online,
          transports: 1,
          isMetered: false,
          isConstrained: false,
        ),
        codec: NetworkHostApi.pigeonChannelCodec,
      );
    final hub = TopicHub(PigeonDeviceSource(messenger))
      ..retain(DaemonTopic.battery);
    await pumpEventQueue();
    hub.retain(DaemonTopic.network);
    await pumpEventQueue();
    final watchedWhileStuck = hub.watched;

    // Act
    pending.complete(
      BatteryHostApi.pigeonChannelCodec.encodeMessage(<Object?>[_battery(70)]),
    );
    await pumpEventQueue();

    // Assert
    expect(watchedWhileStuck, {DaemonTopic.battery, DaemonTopic.network});
    expect(hub.watched, {DaemonTopic.battery, DaemonTopic.network});
    expect(hub.state?.battery?.level, 70);
    expect(hub.state?.network?.kind, NetworkKind.wifi);
  });

  test('an answer arriving after the topic was released is dropped', () async {
    // Arrange
    final messenger = _nativeWithIdentity();
    final pending = Completer<ByteData?>();
    messenger.answerWith(
      channel: 'BatteryHostApi.read',
      answer: (message) => pending.future,
    );
    final hub = TopicHub(PigeonDeviceSource(messenger))
      ..retain(DaemonTopic.battery);
    await pumpEventQueue();
    hub.release(DaemonTopic.battery);

    // Act
    pending.complete(
      BatteryHostApi.pigeonChannelCodec.encodeMessage(<Object?>[_battery(70)]),
    );
    await pumpEventQueue();

    // Assert
    expect(hub.watched, isEmpty);
    expect(hub.state, isNull);
  });
}
