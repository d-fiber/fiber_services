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
import 'package:flutter_test/flutter_test.dart';

import '../../../support/daemon/fake_device_source.dart';

void main() {
  test('listening to the stream wakes the part, cancelling lets it sleep', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    final subscription = daemon.battery.stream.listen((_) {});
    await pumpEventQueue();
    final whileListened = daemon.followedTopics;
    await subscription.cancel();
    await pumpEventQueue();

    // Assert
    expect(whileListened, {DaemonTopic.battery});
    expect(daemon.followedTopics, isEmpty);
  });

  test('the stream gives the current value, then each change', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final levels = <int?>[];
    final subscription = daemon.battery.stream.listen((battery) => levels.add(battery.level));
    await pumpEventQueue();

    // Act
    source.emit(fakeDevice(49));
    await pumpEventQueue();
    await subscription.cancel();

    // Assert
    expect(levels, [50, 49]);
  });

  test('a new listener gets the last value at once', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final first = daemon.battery.stream.listen((_) {});
    await pumpEventQueue();

    // Act
    final value = await daemon.battery.stream.first;
    await first.cancel();

    // Assert
    expect(value.level, 50);
  });

  test('the part wakes with the first listener and sleeps after the last '
      'one', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    final first = daemon.battery.stream.listen((_) {});
    final second = daemon.battery.stream.listen((_) {});
    await pumpEventQueue();
    final whileListened = daemon.followedTopics;
    final listenedWhileListened = [...source.listened];
    await first.cancel();
    await pumpEventQueue();
    final afterFirstCancel = daemon.followedTopics;
    await second.cancel();
    await pumpEventQueue();

    // Assert
    expect(whileListened, {DaemonTopic.battery});
    expect(listenedWhileListened, [
      {DaemonTopic.battery},
    ], reason: 'two listeners start the native observers once');
    expect(afterFirstCancel, {DaemonTopic.battery});
    expect(daemon.followedTopics, isEmpty);
    expect(source.listened.last, isEmpty);
  });

  test('read asks the device without waking the part', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    final battery = await daemon.battery.read();
    await pumpEventQueue();

    // Assert
    expect(battery?.level, 50);
    expect(source.reads, [
      {DaemonTopic.battery},
    ]);
    expect(source.listened, isEmpty);
    expect(daemon.followedTopics, isEmpty);
  });

  test('the value read is given to the next listener', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    await daemon.battery.read();
    source.device = fakeDevice(20);

    // Act
    final replayed = await daemon.battery.stream.first;

    // Assert
    expect(replayed.level, 50);
  });

  test('a part is not told about the changes of another part', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final networks = <DeviceNetwork>[];
    final network = daemon.network.stream.listen(networks.add);
    final battery = daemon.battery.stream.listen((_) {});
    await pumpEventQueue();
    networks.clear();

    // Act
    source.emit(fakeDevice(10));
    await pumpEventQueue();
    await network.cancel();
    await battery.cancel();

    // Assert
    expect(networks, isEmpty);
  });

  test('the value is null before anything is known', () {
    // Arrange
    final source = FakeDeviceSource();

    // Act
    final daemon = Daemon.withSource(source: source);

    // Assert
    expect(daemon.battery.value, isNull);
    expect(source.reads, isEmpty);
    expect(source.listened, isEmpty);
  });

  test('the value is the one read last', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    await daemon.battery.read();

    // Assert
    expect(daemon.battery.value?.level, 50);
    expect(daemon.followedTopics, isEmpty);
  });

  test('the value follows the changes heard by the stream', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final subscription = daemon.battery.stream.listen((_) {});
    await pumpEventQueue();

    // Act
    source.emit(fakeDevice(42));
    await pumpEventQueue();
    final whileListened = daemon.battery.value?.level;
    await subscription.cancel();

    // Assert
    expect(whileListened, 42);
  });

  test('the value is kept once nobody listens anymore', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final subscription = daemon.battery.stream.listen((_) {});
    await pumpEventQueue();
    source.emit(fakeDevice(30));
    await pumpEventQueue();

    // Act
    await subscription.cancel();
    await pumpEventQueue();
    source.emit(fakeDevice(10));
    await pumpEventQueue();

    // Assert
    expect(daemon.followedTopics, isEmpty);
    expect(daemon.battery.value?.level, 30);
  });

  test('reading the value does not wake the part', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    final value = daemon.battery.value;
    await pumpEventQueue();

    // Assert
    expect(value, isNull);
    expect(source.reads, isEmpty);
    expect(source.listened, isEmpty);
  });

  test('a part is an observable of its value', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    await daemon.battery.read();

    // Act
    final Observable<DeviceBattery?> battery = daemon.battery;

    // Assert
    expect(battery.value?.level, 50);
    expect((await battery.stream.first)?.level, 50);
  });

  test('a value mapped from a part follows it, and the part sleeps once it '
      'is closed', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);

    // Act
    final level = daemon.battery.map((battery) => battery?.level);
    final before = level.value;
    await pumpEventQueue();
    final whileFollowed = daemon.followedTopics;
    source.emit(fakeDevice(20));
    await pumpEventQueue();
    final changed = level.value;
    await level.close();
    await pumpEventQueue();

    // Assert
    expect(before, isNull);
    expect(whileFollowed, {DaemonTopic.battery});
    expect(changed, 20);
    expect(daemon.followedTopics, isEmpty);
  });

  test('two parts combine into one value', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final isUploadAllowed = Combined.of2(
      a: daemon.network,
      b: daemon.battery,
      combine: (a, b) => (a?.isOnline ?? false) && (b?.level ?? 0) > 30,
    );
    await pumpEventQueue();
    final isUploadAllowedBefore = isUploadAllowed.value;

    // Act
    source.emit(fakeDevice(20));
    await pumpEventQueue();
    final isUploadAllowedAfterDrain = isUploadAllowed.value;
    await isUploadAllowed.close();
    await pumpEventQueue();

    // Assert
    expect(isUploadAllowedBefore, isTrue);
    expect(isUploadAllowedAfterDrain, isFalse);
    expect(daemon.followedTopics, isEmpty);
  });

  test('a part combines with another observable', () async {
    // Arrange
    final source = FakeDeviceSource();
    final daemon = Daemon.withSource(source: source);
    final isLoggedIn = ObservableBoolean();
    final isSyncAllowed = daemon.network.combineWith(
      other: isLoggedIn,
      combine: (value, other) => (value?.isOnline ?? false) && other,
    );
    await pumpEventQueue();

    // Act
    isLoggedIn.set(true);
    await pumpEventQueue();
    final isAllowedAfterLogin = isSyncAllowed.value;
    await isSyncAllowed.close();
    await isLoggedIn.close();

    // Assert
    expect(isAllowedAfterLogin, isTrue);
  });
}
