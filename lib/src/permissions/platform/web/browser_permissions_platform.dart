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
import 'dart:js_interop';

import 'package:fiber_services/src/device/platforms/log/platform_log.dart';
import 'package:fiber_services/src/permissions/models/location_precision.dart';
import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/permissions/platform/permissions_platform.dart';
import 'package:fiber_services/src/permissions/platform/web/browser_permissions_interop.dart';
import 'package:flutter/foundation.dart';

/// The permissions of the browser: the camera, the microphone, the
/// location and the notifications, read with the Permissions API and asked
/// through each feature.
///
/// `prompt` is [PermissionStatus.notDetermined], and `denied` is
/// [PermissionStatus.permanentlyDenied]: a site cannot ask again.
@internal
final class BrowserPermissionsPlatform implements PermissionsPlatform {
  final StreamController<PermissionState> _changes = StreamController<PermissionState>.broadcast();
  final List<PermissionKind> _followed = [];

  @override
  Stream<PermissionState> get changes => _changes.stream;

  @override
  Future<PermissionState> read(PermissionKind kind) async {
    final status = await _statusOf(kind);
    final state = status?.state ?? _notificationState(kind);
    return _stateOf(kind: kind, state: state);
  }

  @override
  Future<PermissionState> request(PermissionRequest request) async {
    final kind = request.kind;
    try {
      switch (kind) {
        case PermissionKind.camera || PermissionKind.microphone:
          final devices = permissionsNavigator.mediaDevices;
          if (devices == null) return PermissionState(kind: kind, status: PermissionStatus.unavailable);
          final stream = await devices
              .getUserMedia(
                JsMediaConstraints(video: kind == PermissionKind.camera, audio: kind == PermissionKind.microphone),
              )
              .toDart;
          for (final track in stream.getTracks().toDart) {
            track.stop();
          }
        case PermissionKind.location:
          final location = permissionsNavigator.geolocation;
          if (location == null) return PermissionState(kind: kind, status: PermissionStatus.unavailable);
          final answered = Completer<void>();
          void onAnswer(JSAny? answer) => answered.complete();
          location.getCurrentPosition(onAnswer.toJS, onAnswer.toJS);
          await answered.future;
        case PermissionKind.notifications:
          await requestNotificationPermission().toDart;
        case _:
          return PermissionState(kind: kind, status: PermissionStatus.unavailable);
      }
    } on Object catch (error) {
      PlatformLog.failed(action: 'request ${kind.name} in the browser', error: error);
    }
    return read(kind);
  }

  @override
  Future<PermissionState> selectMore(PermissionKind kind) => read(kind);

  @override
  Future<bool> openSettings({PermissionKind? kind}) async => false;

  @override
  void follow(List<PermissionKind> kinds) {
    for (final kind in kinds) {
      if (_followed.contains(kind)) continue;
      _followed.add(kind);
      unawaited(_listen(kind));
    }
  }

  Future<void> _listen(PermissionKind kind) async {
    final status = await _statusOf(kind);
    status?.onchange = (() => _changes.add(_stateOf(kind: kind, state: status.state))).toJS;
  }

  static Future<JsPermissionStatus?> _statusOf(PermissionKind kind) async {
    final permissions = permissionsNavigator.permissions;
    final name = switch (kind) {
      PermissionKind.camera => 'camera',
      PermissionKind.microphone => 'microphone',
      PermissionKind.location => 'geolocation',
      PermissionKind.notifications => 'notifications',
      _ => null,
    };
    if (permissions == null || name == null) return null;
    try {
      return await permissions.query(JsPermissionDescriptor(name: name)).toDart;
    } on Object {
      return null;
    }
  }

  static String? _notificationState(PermissionKind kind) {
    if (kind != PermissionKind.notifications) return null;
    return switch (notificationPermission) {
      'default' => 'prompt',
      final String state => state,
      null => null,
    };
  }

  static PermissionState _stateOf({required PermissionKind kind, required String? state}) => switch (state) {
    'granted' => PermissionState(kind: kind, status: PermissionStatus.granted, precision: LocationPrecision.precise),
    'denied' => PermissionState(kind: kind, status: PermissionStatus.permanentlyDenied),
    _ => PermissionState(kind: kind, status: PermissionStatus.notDetermined, isRationaleNeeded: true),
  };
}
