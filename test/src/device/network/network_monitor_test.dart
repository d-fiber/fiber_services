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
import 'package:fiber_services/src/device/network/network_control.dart';
import 'package:fiber_services/src/device/network/network_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/daemon/fake_device_source.dart';

/// Records what the monitor asks of the platform.
final class _RecordingControl implements NetworkControl {
  final List<Uri?> probeUrls = [];
  int revalidations = 0;
  int confirmations = 0;
  DeviceNetwork? verdict;

  @override
  Future<void> setProbeUrl(Uri? url) async => probeUrls.add(url);

  @override
  Future<DeviceNetwork?> revalidate() async {
    revalidations++;
    return verdict;
  }

  @override
  Future<void> confirm() async => confirmations++;
}

/// A clock the test moves by hand.
final class _Clock {
  Duration now = Duration.zero;

  Duration call() => now;
}

DeviceNetwork _network({
  required NetworkReachability reachability,
  Set<NetworkTransport> transports = const {NetworkTransport.wifi},
}) => DeviceNetwork(kind: NetworkKind.wifi, reachability: reachability, transports: transports, isMetered: false);

DeviceState _state(DeviceNetwork network) =>
    DeviceState(network: network, app: fakeApp, hardware: DeviceHardware.unknown);

RequestOutcome _outcome({RequestFailure? failure, String host = 'a.com'}) => RequestOutcome(
  host: host,
  duration: const Duration(milliseconds: 100),
  timeToFirstByte: const Duration(milliseconds: 80),
  failure: failure,
);

final class _Harness {
  final FakeDeviceSource source = FakeDeviceSource();
  final _RecordingControl control = _RecordingControl();
  final _Clock clock = _Clock();
  final List<DeviceNetwork?> shown = [];
  late final NetworkMonitor monitor = NetworkMonitor(source: source, control: control, clock: clock.call);

  Future<void> follow(DeviceNetwork first) async {
    await monitor.listen(topics: {DaemonTopic.network}, onChange: (state) => shown.add(state.network));
    source.emit(_state(first));
  }

  void push(DeviceNetwork network) => source.emit(_state(network));

  void stall() {
    for (var index = 0; index < 3; index++) {
      monitor.report(_outcome(failure: RequestFailure.timeout));
    }
  }
}

void main() {
  testWidgets('the first network is shown at once', (_) async {
    // Arrange
    final harness = _Harness();

    // Act
    await harness.follow(_network(reachability: NetworkReachability.offline));

    // Assert
    expect(harness.shown.single?.reachability, NetworkReachability.offline);
    harness.monitor.dispose();
  });

  testWidgets('leaving online waits 1.5 seconds', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));
    harness.shown.clear();

    // Act
    harness.push(_network(reachability: NetworkReachability.offline));
    await tester.pump(const Duration(milliseconds: 1400));
    final early = harness.shown.last?.reachability;
    await tester.pump(const Duration(milliseconds: 200));

    // Assert
    expect(early, NetworkReachability.online);
    expect(harness.shown.last?.reachability, NetworkReachability.offline);
  });

  testWidgets('a network that flaps back within the delay is never shown '
      'offline', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));
    harness.shown.clear();

    // Act
    harness.push(_network(reachability: NetworkReachability.offline));
    await tester.pump(const Duration(milliseconds: 800));
    harness.push(_network(reachability: NetworkReachability.online));
    await tester.pump(const Duration(seconds: 3));

    // Assert
    expect(harness.shown.map((network) => network?.reachability), everyElement(NetworkReachability.online));
  });

  testWidgets('going online waits half a second', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.offline));
    harness.shown.clear();

    // Act
    harness.push(_network(reachability: NetworkReachability.online));
    await tester.pump(const Duration(milliseconds: 400));
    final early = harness.shown.last?.reachability;
    await tester.pump(const Duration(milliseconds: 200));

    // Assert
    expect(early, NetworkReachability.offline);
    expect(harness.shown.last?.reachability, NetworkReachability.online);
  });

  testWidgets('three stalled requests show the network degraded and ask the '
      'platform to check it', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));

    // Act
    harness.stall();
    await tester.pump(const Duration(seconds: 2));

    // Assert
    expect(harness.control.revalidations, 1);
    expect(harness.shown.last?.reachability, NetworkReachability.degraded);
  });

  testWidgets('a check that says online clears the stall', (tester) async {
    // Arrange
    final harness = _Harness();
    harness.control.verdict = _network(reachability: NetworkReachability.online);
    await harness.follow(_network(reachability: NetworkReachability.online));

    // Act
    harness.stall();
    await tester.pump(const Duration(seconds: 2));

    // Assert
    expect(harness.shown.last?.reachability, NetworkReachability.online);
  });

  testWidgets('the checks the stalls ask for are 30 seconds apart', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));
    harness.stall();
    await tester.pump();

    // Act
    harness.monitor.report(_outcome());
    harness.stall();
    await tester.pump();
    final soon = harness.control.revalidations;
    harness.clock.now = const Duration(seconds: 31);
    harness.monitor.report(_outcome());
    harness.stall();
    await tester.pump();

    // Assert
    expect(soon, 1);
    expect(harness.control.revalidations, 2);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a request that succeeds while the platform doubts the '
      'network confirms it, at most every 30 seconds', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.degraded));

    // Act
    harness.monitor
      ..report(_outcome())
      ..report(_outcome());
    final first = harness.control.confirmations;
    harness.clock.now = const Duration(seconds: 31);
    harness.monitor.report(_outcome(failure: RequestFailure.httpStatus));
    await tester.pump();

    // Assert
    expect(first, 1);
    expect(harness.control.confirmations, 2);
  });

  testWidgets('a request to the device itself is ignored', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));

    // Act
    for (final host in ['localhost', '127.0.0.1', '::1', 'app.localhost']) {
      for (var index = 0; index < 3; index++) {
        harness.monitor.report(_outcome(failure: RequestFailure.timeout, host: host));
      }
    }
    await tester.pump(const Duration(seconds: 2));

    // Assert
    expect(harness.control.revalidations, 0);
    expect(harness.shown.last?.reachability, NetworkReachability.online);
  });

  testWidgets('the quality starts from the transport and follows the '
      'requests', (_) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));
    final typical = harness.shown.last?.quality.httpRtt;

    // Act
    for (var index = 0; index < 5; index++) {
      harness.monitor.report(
        const RequestOutcome(
          host: 'a.com',
          duration: Duration(milliseconds: 2500),
          timeToFirstByte: Duration(milliseconds: 2400),
        ),
      );
    }

    // Assert
    expect(typical, const Duration(milliseconds: 116));
    expect(harness.shown.last?.quality.effectiveType, EffectiveConnectionType.slow2g);
  });

  testWidgets('a new transport forgets the quality and the stalls', (tester) async {
    // Arrange
    final harness = _Harness();
    await harness.follow(_network(reachability: NetworkReachability.online));
    harness.stall();
    await tester.pump(const Duration(seconds: 2));

    // Act
    harness.push(_network(reachability: NetworkReachability.online, transports: {NetworkTransport.cellular}));
    await tester.pump(const Duration(seconds: 2));

    // Assert
    expect(harness.shown.last?.reachability, NetworkReachability.online);
    expect(harness.shown.last?.quality.httpRtt, const Duration(milliseconds: 137));
  });

  testWidgets('an offline network has no quality', (_) async {
    // Arrange
    final harness = _Harness();

    // Act
    await harness.follow(_network(reachability: NetworkReachability.offline));

    // Assert
    expect(harness.shown.single?.quality, NetworkQuality.unknown);
  });

  testWidgets('setting the probe address tells the platform once', (tester) async {
    // Arrange
    final harness = _Harness();
    final url = Uri.parse('https://api.example.com/generate_204');

    // Act
    harness.monitor
      ..probeUrl = url
      ..probeUrl = url
      ..probeUrl = null;
    await tester.pump();

    // Assert
    expect(harness.control.probeUrls, [url, null]);
  });
}
