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

import '../../support/daemon/fake_device_source.dart';

/// A desktop network as the native code sends it: no kind.
const DeviceNetwork _desktopNetwork = DeviceNetwork(
  kind: null,
  isOnline: true,
  isMetered: false,
);

/// A web network as the browser source reports it: online only.
const DeviceNetwork _webNetwork = DeviceNetwork(
  kind: null,
  isOnline: true,
  isMetered: null,
);

/// The memory of a phone as the native code sends it: no available bytes.
const DeviceMemory _phoneMemory = DeviceMemory(
  totalBytes: 8000,
  availableBytes: 3000,
);

/// A device that reports [network] and [memory], and nothing else.
DeviceState _device({DeviceNetwork? network, DeviceMemory? memory}) =>
    DeviceState(
      network: network,
      memory: memory,
      app: fakeApp,
      hardware: DeviceHardware.unknown,
    );

void main() {
  test('a desktop network reads its kind as unknown', () async {
    // Arrange
    final source = FakeDeviceSource()
      ..device = _device(network: _desktopNetwork);
    final daemon = Daemon.withSource(source: source);

    // Act
    final network = await daemon.network.read();

    // Assert
    expect(network?.kind, isNull);
    expect(network?.isWifi, isFalse);
    expect(network?.isCellular, isFalse);
    expect(network?.isMetered, isFalse);
  });

  test('a web network reads its kind and its cost as unknown', () async {
    // Arrange
    final source = FakeDeviceSource()..device = _device(network: _webNetwork);
    final daemon = Daemon.withSource(source: source);

    // Act
    final network = await daemon.network.read();

    // Assert
    expect(network?.isOnline, isTrue);
    expect(network?.kind, isNull);
    expect(network?.isMetered, isNull);
  });

  test('a phone memory reads the bytes left to the app', () async {
    // Arrange
    final source = FakeDeviceSource()..device = _device(memory: _phoneMemory);
    final daemon = Daemon.withSource(source: source);

    // Act
    final memory = await daemon.memory.read();

    // Assert
    expect(memory?.totalBytes, 8000);
    expect(memory?.availableBytes, 3000);
  });

  test('a memory without available bytes keeps none once rounded', () {
    // Arrange
    const totalBytes = 8 * DeviceMemory.granularity;

    // Act
    final memory = DeviceMemory.rounded(
      totalBytes: totalBytes,
      availableBytes: null,
    );

    // Assert
    expect(memory, const DeviceMemory(totalBytes: totalBytes));
  });

  test('a part a family does not report has no value', () async {
    // Arrange
    final source = FakeDeviceSource()..device = _device(network: _webNetwork);
    final daemon = Daemon.withSource(source: source);

    // Act
    final battery = await daemon.battery.read();
    final accessibility = await daemon.accessibility.read();

    // Assert
    expect(battery, isNull);
    expect(accessibility, isNull);
  });
}
