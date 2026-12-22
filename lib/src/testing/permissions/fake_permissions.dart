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

import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/permissions/platform/permissions_platform.dart';
import 'package:fiber_services/src/testing/permissions/fake_permission.dart';

/// The permissions of the tests: each one a [FakePermission] whose state
/// the test sets and whose requests it reads back. The test bed gives it
/// as `bed.permissions`; every permission starts
/// `PermissionStatus.notDetermined`.
///
/// ```dart
/// final bed = await FiberServicesScan.startForTest();
/// bed.permissions.camera.answers = [PermissionStatus.granted];
/// ```
final class FakePermissions implements PermissionsPlatform {
  final StreamController<PermissionState> _changes = StreamController<PermissionState>.broadcast(sync: true);

  late final Map<PermissionKind, FakePermission> _fakes = {
    for (final kind in PermissionKind.values) kind: FakePermission(kind: kind, onChanged: _changes.add),
  };

  /// The fake of [kind].
  FakePermission of(PermissionKind kind) => _fakes[kind]!;

  /// The camera.
  FakePermission get camera => of(.camera);

  /// The microphone.
  FakePermission get microphone => of(.microphone);

  /// The location.
  FakePermission get location => of(.location);

  /// The photos.
  FakePermission get photos => of(.photos);

  /// Saving photos.
  FakePermission get savePhotos => of(.savePhotos);

  /// The audio files.
  FakePermission get audioFiles => of(.audioFiles);

  /// The notifications.
  FakePermission get notifications => of(.notifications);

  /// The contacts.
  FakePermission get contacts => of(.contacts);

  /// The calendar.
  FakePermission get calendar => of(.calendar);

  /// The reminders.
  FakePermission get reminders => of(.reminders);

  /// Bluetooth.
  FakePermission get bluetooth => of(.bluetooth);

  /// The motion activity.
  FakePermission get motion => of(.motion);

  /// Speech recognition.
  FakePermission get speech => of(.speech);

  /// Tracking.
  FakePermission get tracking => of(.tracking);

  /// Biometrics.
  FakePermission get biometrics => of(.biometrics);

  /// Exact alarms.
  FakePermission get exactAlarm => of(.exactAlarm);

  /// How many times the services opened the page of the app in the
  /// settings.
  int get appSettingsOpenings => _appSettingsOpenings;

  int _appSettingsOpenings = 0;

  @override
  Stream<PermissionState> get changes => _changes.stream;

  @override
  Future<PermissionState> read(PermissionKind kind) async => of(kind).state;

  @override
  Future<PermissionState> request(PermissionRequest request) async => of(request.kind).answer(request);

  @override
  Future<PermissionState> selectMore(PermissionKind kind) async => of(kind).answer(PermissionRequest(kind: kind));

  @override
  Future<bool> openSettings({PermissionKind? kind}) async {
    if (kind == null) {
      _appSettingsOpenings++;
      return true;
    }
    return of(kind).openSettings();
  }

  @override
  void follow(List<PermissionKind> kinds) {}
}
