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

void main() {
  test('a volume of NaN equals itself, so it is not heard as a change', () {
    // Arrange
    const first = DeviceAudio(double.nan);
    const second = DeviceAudio(double.nan);

    // Act
    final changed = const DeviceState(
      audio: first,
      app: AppInfo.unknown,
      hardware: DeviceHardware.unknown,
    ).changedTopics(const DeviceState(audio: second, app: AppInfo.unknown, hardware: DeviceHardware.unknown));

    // Assert
    expect(first, second);
    expect(first.hashCode, second.hashCode);
    expect(changed, isEmpty);
  });

  test('a processor compares every field, its load included', () {
    // Arrange
    const idle = DeviceCpu(cores: 8, model: 'M2', architecture: CpuArchitecture.arm64, load: 0.1);
    const busy = DeviceCpu(cores: 8, model: 'M2', architecture: CpuArchitecture.arm64, load: 0.9);

    // Act
    final isSame = idle == busy;

    // Assert
    expect(isSame, isFalse);
    expect(idle, const DeviceCpu(cores: 8, model: 'M2', architecture: CpuArchitecture.arm64, load: 0.1));
    expect(idle.toString(), 'DeviceCpu(M2, 8 cores, arm64, load: 0.1)');
  });

  test('the accessibility settings compare their text scale', () {
    // Arrange
    const normal = DeviceAccessibility(
      isScreenReaderOn: false,
      isBoldText: false,
      isHighContrast: false,
      isReduceMotion: false,
      isInvertColors: false,
      textScale: 1,
    );
    const large = DeviceAccessibility(
      isScreenReaderOn: false,
      isBoldText: false,
      isHighContrast: false,
      isReduceMotion: false,
      isInvertColors: false,
      textScale: 1.5,
    );

    // Act
    final isSame = normal == large;

    // Assert
    expect(isSame, isFalse);
    expect(<DeviceAccessibility>{normal, large}.contains(normal), isTrue);
    expect(normal.hashCode, isNot(large.hashCode));
  });

  test('the outcome of a request compares every field, its failure included', () {
    // Arrange
    const success = RequestOutcome(host: 'api.example.com', duration: Duration(milliseconds: 120), bytesReceived: 512);
    const failure = RequestOutcome(
      host: 'api.example.com',
      duration: Duration(milliseconds: 120),
      bytesReceived: 512,
      failure: RequestFailure.httpStatus,
    );

    // Act
    final isSame = success == failure;

    // Assert
    expect(isSame, isFalse);
    expect(success.isSuccess, isTrue);
    expect(failure.isSuccess, isFalse);
    expect(
      success,
      const RequestOutcome(host: 'api.example.com', duration: Duration(milliseconds: 120), bytesReceived: 512),
    );
  });

  test('the peripherals and the access settings compare every field', () {
    // Arrange
    const keyboard = DevicePeripherals(isKeyboardConnected: true, isMouseConnected: false, isGamepadConnected: false);
    const mouse = DevicePeripherals(isKeyboardConnected: false, isMouseConnected: true, isGamepadConnected: false);
    const locked = DeviceAccess(isNotificationEnabled: true, isPasscodeSet: true);
    const open = DeviceAccess(isNotificationEnabled: true, isPasscodeSet: false);

    // Act
    final arePeripheralsSame = keyboard == mouse;
    final areAccessesSame = locked == open;

    // Assert
    expect(arePeripheralsSame, isFalse);
    expect(areAccessesSame, isFalse);
    expect(
      keyboard,
      const DevicePeripherals(isKeyboardConnected: true, isMouseConnected: false, isGamepadConnected: false),
    );
    expect(locked, const DeviceAccess(isNotificationEnabled: true, isPasscodeSet: true));
  });
}
