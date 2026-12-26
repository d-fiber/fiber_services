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

import 'package:fiber_services/gen/bridge/permissions/permissions.g.dart';
import 'package:fiber_services/src/device/platforms/native/channel/platform_call.dart';
import 'package:fiber_services/src/permissions/models/calendar_access.dart';
import 'package:fiber_services/src/permissions/models/location_precision.dart';
import 'package:fiber_services/src/permissions/models/location_use.dart';
import 'package:fiber_services/src/permissions/models/notifications_access.dart';
import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/permissions/platform/permissions_platform.dart';
import 'package:flutter/foundation.dart';

/// The permissions read and asked by the native code of fiber_services:
/// Android, iOS and macOS.
///
/// A request waits for the user without a time limit; a read or a native
/// failure gives the status [PermissionStatus.notDetermined] instead of an
/// error.
@internal
final class NativePermissionsPlatform implements PermissionsPlatform, PermissionsFlutterApi {
  final PermissionsHostApi _host = PermissionsHostApi();
  final StreamController<PermissionState> _changes = StreamController<PermissionState>.broadcast();
  bool _isReceiving = false;

  @override
  Stream<PermissionState> get changes => _changes.stream;

  @override
  Future<PermissionState> read(PermissionKind kind) async =>
      _stateOf(message: await guardPlatformCall(() => _host.read(kind.name)), kind: kind);

  @override
  Future<PermissionState> request(PermissionRequest request) async => _stateOf(
    message: await guardPlatformCallWithin(
      call: () => _host.request(
        PermissionRequestMessage(
          kind: request.kind.name,
          isPrecise: request is! LocationRequest || request.precision != LocationPrecision.approximate,
          isAlways: request is LocationRequest && request.use == LocationUse.always,
          isWriteOnly: request is CalendarRequest && request.access == CalendarAccess.writeOnly,
          isProvisional: request is NotificationsRequest && request.access == NotificationsAccess.provisional,
          uses: [
            if (request is BluetoothRequest)
              for (final use in request.uses) use.name,
          ],
        ),
      ),
      timeout: const Duration(days: 1),
    ),
    kind: request.kind,
  );

  @override
  Future<PermissionState> selectMore(PermissionKind kind) async => _stateOf(
    message: await guardPlatformCallWithin(call: () => _host.selectMore(kind.name), timeout: const Duration(days: 1)),
    kind: kind,
  );

  @override
  Future<bool> openSettings({PermissionKind? kind}) async =>
      await guardPlatformCall(() => _host.openSettings(kind?.name)) ?? false;

  @override
  void follow(List<PermissionKind> kinds) {
    if (!_isReceiving) {
      PermissionsFlutterApi.setUp(this);
      _isReceiving = true;
    }
    unawaited(guardPlatformCall(() => _host.follow(kinds.map((kind) => kind.name).toList())));
  }

  @override
  void changed(List<PermissionStateMessage> states) {
    for (final state in states) {
      _changes.add(_stateOf(message: state, kind: PermissionKind.named(state.kind)));
    }
  }

  static PermissionState _stateOf({required PermissionStateMessage? message, required PermissionKind kind}) =>
      switch (message) {
        null => PermissionState(kind: kind, status: PermissionStatus.notDetermined),
        final PermissionStateMessage state => PermissionState(
          kind: kind,
          status: PermissionStatus.values.byName(state.status.name),
          isRationaleNeeded: state.isRationaleNeeded,
          precision: state.isPrecise ? LocationPrecision.precise : LocationPrecision.approximate,
          isAlways: state.isAlways,
          isWriteOnly: state.isWriteOnly,
          isSetUp: state.isSetUp,
        ),
      };
}
