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
import 'package:fiber_services/src/permissions/models/permission_setup_error.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/parts/bluetooth_permission.dart';
import 'package:fiber_services/src/permissions/parts/calendar_permission.dart';
import 'package:fiber_services/src/permissions/parts/location_permission.dart';
import 'package:fiber_services/src/permissions/parts/notifications_permission.dart';
import 'package:fiber_services/src/permissions/parts/permission_part.dart';
import 'package:fiber_services/src/permissions/parts/selectable_permission.dart';
import 'package:fiber_services/src/permissions/platform/create_permissions_platform.dart'
    if (dart.library.js_interop) 'package:fiber_services/src/permissions/platform/web/create_permissions_platform.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/permissions/platform/permissions_platform.dart';
import 'package:flutter/foundation.dart';

/// The permissions of the app, read and asked by the services through
/// their `permissions` getter.
///
/// Using a member in a service is the whole declaration: the build finds
/// each `permissions.<member>` and its options, and `fiber build` writes
/// the native files (`Info.plist`, its translations, `AndroidManifest.xml`,
/// the entitlements of macOS). The reason shown by the system is the row
/// `permissions;<member>_reason` of the strings of the app, such as
/// `permissions;camera_reason`.
///
/// ```dart
/// late final Observable<CameraAccess> cameraAccess = permissions.camera.status.map(accessOf);
///
/// Future<void> allowCamera() async {
///   final status = await permissions.camera.request();
///   if (!status.isAllowed) log.info(message: 'Camera refused.', data: {'status': status.name});
/// }
/// ```
final class Permissions {
  /// The permissions of the app, which the `permissions` getter of the
  /// services reads.
  static final Permissions instance = Permissions._(createPermissionsPlatform());
  PermissionsPlatform _platform;
  final PermissionsPlatform _real;
  StreamSubscription<PermissionState>? _changes;
  final Map<PermissionKind, PermissionPart> _parts = {};
  final Map<PermissionKind, Completer<PermissionStatus>> _pending = {};
  Future<void> _queue = Future<void>.value();
  final List<PermissionKind> _followed = [];

  Permissions._(PermissionsPlatform platform) : _platform = platform, _real = platform;

  /// The camera.
  PermissionPart get camera => _basic(.camera);

  /// The microphone.
  PermissionPart get microphone => _basic(.microphone);

  /// The location: approximate or precise, while the app is used or
  /// always.
  LocationPermission get location => _part(
    kind: .location,
    create: () => LocationPermission(ask: _ask, openSettings: _openSettingsOf),
  ) as LocationPermission;

  /// Reading the photos and videos, in full or the ones the user picked.
  SelectablePermission get photos => _selectable(.photos);

  /// Adding photos and videos to the library without reading it.
  PermissionPart get savePhotos => _basic(.savePhotos);

  /// Reading the audio files. Android only.
  PermissionPart get audioFiles => _basic(.audioFiles);

  /// Showing notifications.
  NotificationsPermission get notifications => _part(
    kind: .notifications,
    create: () => NotificationsPermission(ask: _ask, openSettings: _openSettingsOf),
  ) as NotificationsPermission;

  /// Reading the contacts, in full or the ones the user picked (iOS 18).
  SelectablePermission get contacts => _selectable(.contacts);

  /// The calendar, in full or for writing only.
  CalendarPermission get calendar => _part(
    kind: .calendar,
    create: () => CalendarPermission(ask: _ask, openSettings: _openSettingsOf),
  ) as CalendarPermission;

  /// The reminders. Apple only.
  PermissionPart get reminders => _basic(.reminders);

  /// Bluetooth devices.
  BluetoothPermission get bluetooth => _part(
    kind: .bluetooth,
    create: () => BluetoothPermission(ask: _ask, openSettings: _openSettingsOf),
  ) as BluetoothPermission;

  /// The motion and fitness activity. Android and iOS.
  PermissionPart get motion => _basic(.motion);

  /// Speech recognition. Apple only.
  PermissionPart get speech => _basic(.speech);

  /// Tracking across the apps of other companies. iOS only.
  PermissionPart get tracking => _basic(.tracking);

  /// Face ID on iOS; granted by the declaration on Android.
  PermissionPart get biometrics => _basic(.biometrics);

  /// Alarms at an exact time. Android only: a page of the settings, not a
  /// dialog.
  PermissionPart get exactAlarm => _basic(.exactAlarm);

  /// Asks for [parts] one after the other, each with its default options,
  /// and gives their statuses in the same order.
  ///
  /// ```dart
  /// final statuses = await permissions.request([permissions.camera, permissions.microphone]);
  /// final isCallReady = statuses.every((status) => status.isAllowed);
  /// ```
  Future<List<PermissionStatus>> request(List<PermissionPart> parts) async => [
    for (final part in parts) await part.request(),
  ];

  /// Opens the page of the app in the settings of the system; false when
  /// nothing could be opened.
  Future<bool> openSettings() => _openSettingsOf(null);

  /// Reads [kinds], the permissions the services of a package use, and
  /// follows them as the user changes them in the settings.
  ///
  /// The generated `FiberServices.initialize` calls it before the `initialize()`
  /// of the services, so that every status is known when they start.
  @internal
  Future<void> start(List<PermissionKind> kinds) async {
    _listen();
    final added = [
      for (final kind in kinds)
        if (!_followed.contains(kind)) kind,
    ];
    if (added.isEmpty) return;
    _followed.addAll(added);
    _platform.follow(_followed);
    await Future.wait(added.map(_read).toList());
  }

  /// Makes every permission read and asked through [platform], such as the
  /// `FakePermissions` of the test bed; null goes back to the device.
  /// Every status is forgotten.
  @internal
  void debugPlatform(PermissionsPlatform? platform) {
    unawaited(_changes?.cancel());
    _changes = null;
    _platform = platform ?? _real;
    _parts.clear();
    _pending.clear();
    _followed.clear();
    _queue = Future<void>.value();
  }

  PermissionPart _basic(PermissionKind kind) => _part(
    kind: kind,
    create: () => BasicPermission(kind: kind, ask: _ask, openSettings: _openSettingsOf),
  );

  SelectablePermission _selectable(PermissionKind kind) => _part(
    kind: kind,
    create: () => SelectablePermission(
      kind: kind,
      ask: _ask,
      openSettings: _openSettingsOf,
      selectMore: () => _enqueue(kind: kind, call: () => _platform.selectMore(kind)),
    ),
  ) as SelectablePermission;

  PermissionPart _part({required PermissionKind kind, required PermissionPart Function() create}) {
    if (_parts[kind] case final PermissionPart part) return part;
    _listen();
    final part = create();
    _parts[kind] = part;
    if (!_followed.contains(kind)) unawaited(_read(kind));
    return part;
  }

  Future<void> _read(PermissionKind kind) async {
    final part = _parts[kind] ?? _partOf(kind);
    if (!part.isSupported) return;
    part.apply(await _platform.read(kind));
  }

  PermissionPart _partOf(PermissionKind kind) => switch (kind) {
    PermissionKind.location => location,
    PermissionKind.calendar => calendar,
    PermissionKind.notifications => notifications,
    PermissionKind.bluetooth => bluetooth,
    PermissionKind.photos || PermissionKind.contacts => _selectable(kind),
    _ => _basic(kind),
  };

  void _listen() => _changes ??= _platform.changes.listen(_onChanged);

  void _onChanged(PermissionState state) => _parts[state.kind]?.apply(state);

  Future<PermissionStatus> _ask(PermissionRequest request) {
    final part = _partOf(request.kind);
    if (!part.isSupported) return Future.value(PermissionStatus.unavailable);
    if (!part.needsAsking(request)) return Future.value(part.status.value);
    if (_pending[request.kind] case final Completer<PermissionStatus> pending) return pending.future;
    final done = Completer<PermissionStatus>();
    _pending[request.kind] = done;
    return _enqueue(kind: request.kind, call: () => _platform.request(request), done: done);
  }

  Future<PermissionStatus> _enqueue({
    required PermissionKind kind,
    required Future<PermissionState> Function() call,
    Completer<PermissionStatus>? done,
  }) {
    final completer = done ?? Completer<PermissionStatus>();
    _queue = _queue.then((_) async {
      try {
        final state = await call();
        final part = _partOf(kind)..apply(state);
        if (!state.isSetUp) throw PermissionSetupError(kind);
        completer.complete(part.status.value);
      } on Object catch (error, stack) {
        completer.completeError(error, stack);
      } finally {
        if (identical(_pending[kind], completer)) _pending.remove(kind);
      }
    });
    return completer.future;
  }

  Future<bool> _openSettingsOf(PermissionKind? kind) async {
    final isOpened = await _platform.openSettings(kind: kind);
    if (kind != null) await _read(kind);
    return isOpened;
  }
}
