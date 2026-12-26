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

void main() {
  late FakePermissions fake;

  setUp(() {
    fake = FakePermissions();
    Permissions.instance.debugPlatform(fake);
    addTearDown(() => Permissions.instance.debugPlatform(null));
  });

  test('a calendar granted for writing only is asked again for full access', () async {
    // Arrange
    fake.calendar.onRequest = (request) => PermissionStatus.granted;
    final calendar = Permissions.instance.calendar;
    await calendar.request(access: CalendarAccess.writeOnly);

    // Act
    await calendar.request();

    // Assert
    expect(fake.calendar.requests.map((request) => (request as CalendarRequest).access), [
      CalendarAccess.writeOnly,
      CalendarAccess.full,
    ]);
    expect(calendar.isWriteOnly.value, isFalse);
  });

  test('a calendar granted for writing only says so', () async {
    // Arrange
    fake.calendar.answers = [PermissionStatus.granted];

    // Act
    await Permissions.instance.calendar.request(access: CalendarAccess.writeOnly);

    // Assert
    expect(Permissions.instance.calendar.isWriteOnly.value, isTrue);
  });

  test('provisional notifications are asked again for the full alerts', () async {
    // Arrange
    fake.notifications.answers = [PermissionStatus.provisional, PermissionStatus.granted];
    final notifications = Permissions.instance.notifications;
    await notifications.request(access: NotificationsAccess.provisional);

    // Act
    final status = await notifications.request();

    // Assert
    expect(status, PermissionStatus.granted);
    expect(fake.notifications.requests.map((request) => (request as NotificationsRequest).access), [
      NotificationsAccess.provisional,
      NotificationsAccess.full,
    ]);
  });

  test('bluetooth asks for the uses it is given', () async {
    // Arrange
    fake.bluetooth.answers = [PermissionStatus.granted];

    // Act
    await Permissions.instance.bluetooth.request(uses: const [BluetoothUse.advertise]);

    // Assert
    expect((fake.bluetooth.requests.single as BluetoothRequest).uses, [BluetoothUse.advertise]);
  });

  test('limited photos let the user select more', () async {
    // Arrange
    fake.photos
      ..status = PermissionStatus.limited
      ..answers = [PermissionStatus.granted];
    await Permissions.instance.start([PermissionKind.photos]);

    // Act
    final status = await Permissions.instance.photos.selectMore();

    // Assert
    expect(status, PermissionStatus.granted);
    expect(fake.photos.requests, hasLength(1));
  });

  test('the settings of a permission and of the app open, and the status is read again', () async {
    // Arrange
    fake.camera.isSettingsOpenable = false;

    // Act
    final isCameraOpened = await Permissions.instance.camera.openSettings();
    final isAppOpened = await Permissions.instance.openSettings();

    // Assert
    expect(isCameraOpened, isFalse);
    expect(isAppOpened, isTrue);
    expect(fake.camera.settingsOpenings, 1);
    expect(fake.appSettingsOpenings, 1);
  });

  test('every permission has its fake and its part', () {
    // Arrange
    final parts = [
      Permissions.instance.camera,
      Permissions.instance.microphone,
      Permissions.instance.location,
      Permissions.instance.photos,
      Permissions.instance.savePhotos,
      Permissions.instance.audioFiles,
      Permissions.instance.notifications,
      Permissions.instance.contacts,
      Permissions.instance.calendar,
      Permissions.instance.reminders,
      Permissions.instance.bluetooth,
      Permissions.instance.motion,
      Permissions.instance.speech,
      Permissions.instance.tracking,
      Permissions.instance.biometrics,
      Permissions.instance.exactAlarm,
    ];

    // Act
    final fakes = [
      fake.camera,
      fake.microphone,
      fake.location,
      fake.photos,
      fake.savePhotos,
      fake.audioFiles,
      fake.notifications,
      fake.contacts,
      fake.calendar,
      fake.reminders,
      fake.bluetooth,
      fake.motion,
      fake.speech,
      fake.tracking,
      fake.biometrics,
      fake.exactAlarm,
    ];

    // Assert
    expect([for (final part in parts) part.kind], PermissionKind.values);
    expect([for (final fake in fakes) fake.kind], PermissionKind.values);
  });

  test('a fake without an answer left says which one the test forgot', () async {
    // Arrange
    final camera = Permissions.instance.camera;

    // Act
    Future<PermissionStatus> act() => camera.request();

    // Assert
    await expectLater(act(), throwsA(isA<FakeMemberMissingError>()));
  });
}
