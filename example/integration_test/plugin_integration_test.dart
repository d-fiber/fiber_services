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

import 'dart:async';
import 'dart:io';

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

final bool _isPhone = Platform.isIOS || Platform.isAndroid;
final bool _isApple = Platform.isIOS || Platform.isMacOS;
final bool _isDesktop =
    Platform.isMacOS || Platform.isLinux || Platform.isWindows;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final daemon = Daemon.instance;

  testWidgets('the app and the device describe themselves', (tester) async {
    // Act
    final app = await daemon.app.read();
    final hardware = await daemon.hardware.read();

    // Assert
    expect(app?.packageName, isNotEmpty);
    expect(app?.name, isNotEmpty);
    expect(app?.version, '1.0.0');
    expect(app?.buildNumber, '1');
    expect(app?.isElevated, _isDesktop ? isNotNull : isNull);
    expect(app?.isSandboxed, _isDesktop ? isNotNull : isNull);
    expect(hardware?.model, isNotEmpty);
    expect(hardware?.osVersion, isNotEmpty);
    if (_isApple) {
      expect(hardware?.manufacturer, 'Apple');
      expect(hardware?.osVersion, matches(RegExp(r'^\d+\.\d+(\.\d+)?$')));
    }
    if (Platform.isMacOS) {
      expect(hardware?.osName, 'macOS');
      expect(hardware?.hasHaptics, isNull);
    } else if (Platform.isIOS) {
      expect(hardware?.osName, anyOf('iOS', 'iPadOS'));
      expect(hardware?.hasHaptics, isNotNull);
    } else {
      expect(hardware?.osName, isNotEmpty);
    }
  });

  testWidgets('the network, battery and thermal parts answer', (tester) async {
    // Act
    final network = await daemon.network.read();
    final battery = await daemon.battery.read();
    final thermal = await daemon.thermal.read();

    // Assert
    expect(network, isNotNull);
    expect(network?.isMetered, isNotNull);
    expect(network?.kind, _isPhone ? isNotNull : isNull);
    expect(battery, isNotNull);
    expect(battery?.level ?? 0, inInclusiveRange(0, 100));
    if (battery?.state == BatteryState.noBattery) {
      expect(battery?.level, isNull);
    }
    expect(
      thermal,
      Platform.isIOS ? isNot(ThermalState.unknown) : ThermalState.unknown,
    );
  });

  testWidgets('storage, memory and processor are consistent', (tester) async {
    // Act
    final storage = await daemon.storage.read();
    final memory = await daemon.memory.read();
    final cpu = await daemon.cpu.read();

    // Assert
    const step = 100 * 1024 * 1024;
    expect(storage?.totalBytes, greaterThan(0));
    expect(storage?.freeBytes, lessThanOrEqualTo(storage?.totalBytes ?? 0));
    expect((storage?.freeBytes ?? 1) % step, 0);
    expect(storage?.usedFraction, inInclusiveRange(0, 1));
    expect(memory?.totalBytes, greaterThan(0));
    expect(memory?.availableBytes ?? 0, lessThanOrEqualTo(memory!.totalBytes));
    expect((memory.availableBytes ?? 0) % step, 0);
    if (_isDesktop) {
      expect(memory.availableBytes, isNotNull);
      expect(cpu?.cores, greaterThan(0));
      expect(cpu?.model, isNotEmpty);
      expect(cpu?.load ?? 0, inInclusiveRange(0, 1));
    } else {
      expect(cpu, isNull);
    }
  });

  testWidgets('region, window and settings answer where reported', (
    tester,
  ) async {
    // Act
    final region = await daemon.region.read();
    final window = await daemon.window.read();
    final accessibility = await daemon.accessibility.read();

    // Assert
    expect(region?.timeZoneId, isNotEmpty);
    expect(region?.measurementSystem, isNotNull);
    expect(window, _isDesktop ? isNotNull : isNull);
    expect(window?.isMinimized ?? false, isFalse);
    if (_isPhone) {
      expect(accessibility?.textScale, greaterThan(0));
    } else {
      expect(accessibility, isNull);
    }
  });

  testWidgets('the phone parts answer on phones only', (tester) async {
    // Act
    final audio = await daemon.audio.read();
    final dataSaver = await daemon.dataSaver.read();
    final hdr = await daemon.hdr.read();
    final peripherals = await daemon.peripherals.read();
    final access = await daemon.access.read();

    // Assert
    if (_isPhone) {
      expect(audio?.volume, inInclusiveRange(0, 1));
      expect(dataSaver, isNotNull);
      expect(hdr, isNotNull);
      expect(peripherals?.hasGamepad, isFalse);
      expect(access?.notificationsEnabled, isFalse);
    } else {
      expect(audio, isNull);
      expect(dataSaver, isNull);
      expect(hdr, isNull);
      expect(peripherals, isNull);
      expect(access, isNull);
    }
  });

  testWidgets('a read fills the value of its part', (tester) async {
    // Act
    final read = await daemon.network.read();

    // Assert
    expect(daemon.network.value, read);
  });

  testWidgets('the network turns online once the internet answers', (
    tester,
  ) async {
    // Arrange
    final online = Completer<DeviceNetwork>();

    // Act
    final subscription = daemon.network.stream.listen((network) {
      if (network.isOnline && !online.isCompleted) online.complete(network);
    });
    final network = await online.future.timeout(const Duration(seconds: 15));
    await subscription.cancel();

    // Assert
    expect(network.isOnline, isTrue);
    expect((await daemon.network.read())?.isOnline, isTrue);
  });

  testWidgets('every part wakes while its stream is listened', (tester) async {
    // Arrange
    final parts = <DaemonPart<Object>>[
      daemon.network,
      daemon.battery,
      daemon.window,
      daemon.storage,
      daemon.thermal,
      daemon.audio,
      daemon.memory,
      daemon.dataSaver,
      daemon.region,
      daemon.hdr,
      daemon.peripherals,
      daemon.accessibility,
      daemon.access,
      daemon.cpu,
      daemon.app,
    ];

    // Act
    final subscriptions = <StreamSubscription<Object>>[
      for (final part in parts) part.stream.listen((_) {}),
    ];
    await tester.pump(const Duration(seconds: 1));
    final whileListened = daemon.watchedTopics;
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    await tester.pump(const Duration(milliseconds: 200));

    // Assert
    expect(whileListened, containsAll(DaemonTopic.values));
    expect(daemon.watchedTopics, isEmpty);
  });

  testWidgets('a subscription follows the topics it is given', (tester) async {
    // Act
    final subscription = daemon.watch(
      topics: {DaemonTopic.network, DaemonTopic.battery},
      onChange: () {},
    );
    await tester.pump(const Duration(milliseconds: 500));
    final first = daemon.watchedTopics;
    subscription.topics = {DaemonTopic.region};
    await tester.pump(const Duration(milliseconds: 500));
    final second = daemon.watchedTopics;
    subscription.cancel();
    await tester.pump(const Duration(milliseconds: 200));

    // Assert
    expect(first, {DaemonTopic.network, DaemonTopic.battery});
    expect(second, {DaemonTopic.region});
    expect(daemon.watchedTopics, isEmpty);
  });

  testWidgets('the events can be listened and cancelled', (tester) async {
    // Act
    final subscriptions = <StreamSubscription<void>>[
      daemon.shakes.stream.listen((_) {}),
      daemon.clockChanges.stream.listen((_) {}),
      daemon.wakes.stream.listen((_) {}),
    ];
    await tester.pump(const Duration(milliseconds: 500));
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    await tester.pump(const Duration(milliseconds: 200));

    // Assert
    expect(daemon.watchedTopics, isEmpty);
  });

  testWidgets('an override replaces the device until removed', (tester) async {
    // Arrange
    final real = await daemon.region.read();
    final app = await daemon.app.read();

    // Act
    daemon.debugOverride(
      DeviceState(
        app: app!,
        hardware: DeviceHardware.unknown,
        region: const DeviceRegion(
          timeZoneId: 'Pacific/Auckland',
          measurementSystem: MeasurementSystem.metric,
        ),
      ),
    );
    final overridden = daemon.region.value;
    daemon.debugOverride(null);
    final restored = await daemon.region.read();

    // Assert
    expect(overridden?.timeZoneId, 'Pacific/Auckland');
    expect(restored, real);
  });

  testWidgets('a thousand reads in a row stay consistent', (tester) async {
    // Act
    final regions = await Future.wait<DeviceRegion?>([
      for (var index = 0; index < 1000; index++) daemon.region.read(),
    ]);

    // Assert
    expect(regions.toSet(), hasLength(1));
  });
}
