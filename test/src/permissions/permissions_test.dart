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
import 'package:fiber_services/testing.dart';
import 'package:flutter/foundation.dart';

void main() {
  late FakePermissions fake;

  setUp(() {
    fake = FakePermissions();
    Permissions.instance.debugPlatform(fake);
    addTearDown(() => Permissions.instance.debugPlatform(null));
  });

  test('the start reads the status of each permission the services use', () async {
    // Arrange
    fake.camera.status = PermissionStatus.granted;

    // Act
    await Permissions.instance.start([PermissionKind.camera]);

    // Assert
    expect(Permissions.instance.camera.status.value, PermissionStatus.granted);
  });

  test('a request takes the answer of the user, and its status follows', () async {
    // Arrange
    fake.camera.answers = [PermissionStatus.denied];
    await Permissions.instance.start([PermissionKind.camera]);

    // Act
    final status = await Permissions.instance.camera.request();

    // Assert
    expect(status, PermissionStatus.denied);
    expect(Permissions.instance.camera.status.value, PermissionStatus.denied);
    expect(Permissions.instance.camera.isRationaleNeeded.value, isTrue);
    expect(fake.camera.requests, hasLength(1));
  });

  test('a permission denied for good shows nothing and uses no answer', () async {
    // Arrange
    fake.microphone.status = PermissionStatus.permanentlyDenied;
    await Permissions.instance.start([PermissionKind.microphone]);

    // Act
    final status = await Permissions.instance.microphone.request();

    // Assert
    expect(status, PermissionStatus.permanentlyDenied);
    expect(fake.microphone.requests, isEmpty);
  });

  test('two requests of the same permission at once show one dialog', () async {
    // Arrange
    fake.camera.answers = [PermissionStatus.granted];
    await Permissions.instance.start([PermissionKind.camera]);

    // Act
    final statuses = await Future.wait([Permissions.instance.camera.request(), Permissions.instance.camera.request()]);

    // Assert
    expect(statuses, [PermissionStatus.granted, PermissionStatus.granted]);
    expect(fake.camera.requests, hasLength(1));
  });

  test('request asks one permission after the other, in order', () async {
    // Arrange
    final asked = <PermissionKind>[];
    fake.camera.onRequest = (request) {
      asked.add(request.kind);
      return PermissionStatus.granted;
    };
    fake.microphone.onRequest = (request) {
      asked.add(request.kind);
      return PermissionStatus.denied;
    };
    await Permissions.instance.start([PermissionKind.camera, PermissionKind.microphone]);

    // Act
    final statuses = await Permissions.instance.request([Permissions.instance.camera, Permissions.instance.microphone]);

    // Assert
    expect(statuses, [PermissionStatus.granted, PermissionStatus.denied]);
    expect(asked, [PermissionKind.camera, PermissionKind.microphone]);
  });

  test('a request the native files do not hold throws a PermissionSetupError', () async {
    // Arrange
    fake.camera.isSetUp = false;
    await Permissions.instance.start([PermissionKind.camera]);

    // Act
    Future<PermissionStatus> act() => Permissions.instance.camera.request();

    // Assert
    await expectLater(act(), throwsA(isA<PermissionSetupError>()));
  });

  test('a location granted while in use is asked again for always', () async {
    // Arrange
    fake.location
      ..status = PermissionStatus.granted
      ..answers = [PermissionStatus.granted];
    await Permissions.instance.start([PermissionKind.location]);

    // Act
    await Permissions.instance.location.request(use: LocationUse.always);

    // Assert
    expect((fake.location.requests.single as LocationRequest).use, LocationUse.always);
    expect(Permissions.instance.location.isAlways.value, isTrue);
    expect(Permissions.instance.location.precision.value, LocationPrecision.precise);
  });

  test('a change in the settings reaches the stream of the status', () async {
    // Arrange
    await Permissions.instance.start([PermissionKind.photos]);
    final statuses = <PermissionStatus>[];
    final subscription = Permissions.instance.photos.status.stream.listen(statuses.add);
    addTearDown(subscription.cancel);

    // Act
    fake.photos.status = PermissionStatus.limited;
    await pumpEventQueue();

    // Assert
    expect(statuses, contains(PermissionStatus.limited));
    expect(Permissions.instance.photos.status.value, PermissionStatus.limited);
  });

  test('a permission the platform lacks is unavailable and asks nothing', () async {
    // Arrange
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    // Act
    final status = await Permissions.instance.tracking.request();

    // Assert
    expect(status, PermissionStatus.unavailable);
    expect(Permissions.instance.tracking.isSupported, isFalse);
    expect(fake.tracking.requests, isEmpty);
  });

  test('the reason of a permission is its name in snake case', () {
    // Arrange
    const kind = PermissionKind.savePhotos;

    // Act
    final id = kind.reasonId;

    // Assert
    expect(id, 'save_photos_reason');
  });
}
