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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/clock_events.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/power_events.g.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/shake.g.dart';
import 'package:fiber_services/src/core/daemon/native/events/clock_event_source.dart';
import 'package:fiber_services/src/core/daemon/native/events/shake_event_source.dart';
import 'package:fiber_services/src/core/daemon/native/events/wake_event_source.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/daemon/fake_device_source.dart';
import '../../support/daemon/fake_messenger.dart';

const String _shaken = 'ShakeFlutterApi.shaken';

FakeMessenger _phone() => FakeMessenger()
  ..answer(
    channel: 'ShakeHostApi.listen',
    value: null,
    codec: ShakeHostApi.pigeonChannelCodec,
  );

Daemon _daemonOn(FakeMessenger messenger) => Daemon.withSource(
  source: FakeDeviceSource(),
  shakeSource: ShakeEventSource(messenger).events,
);

Future<void> _shake(FakeMessenger messenger) async {
  await messenger.deliver(
    channel: _shaken,
    message: null,
    codec: ShakeFlutterApi.pigeonChannelCodec,
  );
}

List<Object?> _listenCalls(FakeMessenger messenger) =>
    messenger.arguments['ShakeHostApi.listen'] ?? const [];

void main() {
  test('several listeners share one native listen', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);

    // Act
    final first = daemon.shakes.stream.listen((_) {});
    final second = daemon.shakes.stream.listen((_) {});
    await pumpEventQueue();
    await first.cancel();
    await pumpEventQueue();
    final callsWithOneLeft = List.of(_listenCalls(messenger));
    await second.cancel();
    await pumpEventQueue();

    // Assert
    expect(callsWithOneLeft, [
      [true],
    ]);
    expect(_listenCalls(messenger), [
      [true],
      [false],
    ]);
  });

  test('listening again after a cancel wakes the sensor again', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);
    final shakes = <void>[];
    await daemon.shakes.stream.listen((_) {}).cancel();
    await pumpEventQueue();

    // Act
    daemon.shakes.stream.listen(shakes.add);
    await pumpEventQueue();
    await _shake(messenger);
    await pumpEventQueue();

    // Assert
    expect(_listenCalls(messenger), [
      [true],
      [false],
      [true],
    ]);
    expect(shakes, hasLength(1));
  });

  test('a shake before the first listener is lost', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);
    final shakes = <void>[];
    await _shake(messenger);

    // Act
    daemon.shakes.stream.listen(shakes.add);
    await pumpEventQueue();

    // Assert
    expect(shakes, isEmpty);
  });

  test('a shake after the last cancel has no receiver', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);
    await daemon.shakes.stream.listen((_) {}).cancel();
    await pumpEventQueue();

    // Act
    final reply = await messenger.deliver(
      channel: _shaken,
      message: null,
      codec: ShakeFlutterApi.pigeonChannelCodec,
    );

    // Assert
    expect(reply, isNull);
    expect(messenger.hasReceiver(_shaken), isFalse);
  });

  test('a burst of 1000 shakes reaches the listener', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);
    var count = 0;
    daemon.shakes.stream.listen((_) => count++);
    await pumpEventQueue();

    // Act
    for (var step = 0; step < 1000; step++) {
      await _shake(messenger);
    }
    await pumpEventQueue();

    // Assert
    expect(count, 1000);
  });

  test(
    'a listener cancelling during a shake does not stop the others',
    () async {
      // Arrange
      final messenger = _phone();
      final daemon = _daemonOn(messenger);
      var cancelledCount = 0;
      var otherCount = 0;
      late final StreamSubscription<void> cancelling;
      cancelling = daemon.shakes.stream.listen((_) {
        cancelledCount++;
        unawaited(cancelling.cancel());
      });
      daemon.shakes.stream.listen((_) => otherCount++);
      await pumpEventQueue();

      // Act
      await _shake(messenger);
      await pumpEventQueue();
      await _shake(messenger);
      await pumpEventQueue();

      // Assert
      expect(cancelledCount, 1);
      expect(otherCount, 2);
    },
  );

  test('two shakes in a row are two events', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);
    var count = 0;
    daemon.shakes.stream.listen((_) => count++);
    await pumpEventQueue();

    // Act
    await _shake(messenger);
    await _shake(messenger);
    await pumpEventQueue();

    // Assert
    expect(count, 2);
  });

  test('a platform without sensor keeps the stream open and silent', () async {
    // Arrange
    final messenger = FakeMessenger()
      ..fail(channel: 'ShakeHostApi.listen', code: 'no-sensor');
    final daemon = _daemonOn(messenger);
    final errors = <Object>[];
    var done = false;

    // Act
    daemon.shakes.stream.listen(
      (_) {},
      onError: errors.add,
      onDone: () => done = true,
    );
    await pumpEventQueue();

    // Assert
    expect(errors, isEmpty);
    expect(done, isFalse);
  });

  test('a platform without the plugin does not throw', () async {
    // Arrange
    final messenger = FakeMessenger();
    final daemon = _daemonOn(messenger);
    final errors = <Object>[];

    // Act
    daemon.shakes.stream.listen((_) {}, onError: errors.add);
    await pumpEventQueue();

    // Assert
    expect(errors, isEmpty);
    expect(messenger.sent, ['ShakeHostApi.listen']);
  });

  test('listening and cancelling 50 times quickly ends asleep', () async {
    // Arrange
    final messenger = _phone();
    final daemon = _daemonOn(messenger);

    // Act
    for (var step = 0; step < 50; step++) {
      await daemon.shakes.stream.listen((_) {}).cancel();
    }
    await pumpEventQueue();

    // Assert
    expect(_listenCalls(messenger), hasLength(100));
    expect(_listenCalls(messenger).last, [false]);
    expect(messenger.hasReceiver(_shaken), isFalse);
  });

  test('a second source on the same channel takes the events over', () async {
    // Arrange
    final messenger = _phone();
    final before = <void>[];
    final after = <void>[];
    await ShakeEventSource(messenger)
        .listen(isListening: true, onEvent: () => before.add(null));

    // Act
    await ShakeEventSource(messenger)
        .listen(isListening: true, onEvent: () => after.add(null));
    await _shake(messenger);

    // Assert
    expect(before, isEmpty);
    expect(after, hasLength(1));
  });

  test('a clock change reaches the clock stream', () async {
    // Arrange
    final messenger = FakeMessenger()
      ..answer(
        channel: 'ClockEventsHostApi.listen',
        value: null,
        codec: ClockEventsHostApi.pigeonChannelCodec,
      );
    final daemon = Daemon.withSource(
      source: FakeDeviceSource(),
      clockSource: ClockEventSource(messenger).events,
    );
    var count = 0;
    daemon.clockChanges.stream.listen((_) => count++);
    await pumpEventQueue();

    // Act
    await messenger.deliver(
      channel: 'ClockEventsFlutterApi.changed',
      message: null,
      codec: ClockEventsFlutterApi.pigeonChannelCodec,
    );
    await pumpEventQueue();

    // Assert
    expect(count, 1);
  });

  test('a wake-up reaches the wake stream', () async {
    // Arrange
    final messenger = FakeMessenger()
      ..answer(
        channel: 'PowerEventsHostApi.listen',
        value: null,
        codec: PowerEventsHostApi.pigeonChannelCodec,
      );
    final daemon = Daemon.withSource(
      source: FakeDeviceSource(),
      wakeSource: WakeEventSource(messenger).events,
    );
    var count = 0;
    daemon.wakes.stream.listen((_) => count++);
    await pumpEventQueue();

    // Act
    await messenger.deliver(
      channel: 'PowerEventsFlutterApi.woke',
      message: null,
      codec: PowerEventsFlutterApi.pigeonChannelCodec,
    );
    await pumpEventQueue();

    // Assert
    expect(count, 1);
  });
}
