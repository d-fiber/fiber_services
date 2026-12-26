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

import 'package:fiber_services/src/permissions/models/bluetooth_use.dart';
import 'package:fiber_services/src/permissions/models/calendar_access.dart';
import 'package:fiber_services/src/permissions/models/location_precision.dart';
import 'package:fiber_services/src/permissions/models/location_use.dart';
import 'package:fiber_services/src/permissions/models/notifications_access.dart';
import 'package:fiber_services/src/permissions/models/permission_kind.dart';

/// One request of a permission, with the options of its kind, as a test
/// reads it back from `FakePermission.requests`.
///
/// ```dart
/// expect(bed.permissions.location.requests.single, isA<LocationRequest>().having((r) => r.use, 'use', LocationUse.always));
/// ```
sealed class PermissionRequest {
  const PermissionRequest();

  /// The request of [kind] with the default options of its kind.
  factory PermissionRequest.of(PermissionKind kind) => switch (kind) {
    PermissionKind.location => const LocationRequest(),
    PermissionKind.calendar => const CalendarRequest(),
    PermissionKind.notifications => const NotificationsRequest(),
    PermissionKind.bluetooth => const BluetoothRequest(),
    _ => BasicRequest(kind),
  };

  /// The permission asked for.
  PermissionKind get kind;
}

/// The request of a permission without options, such as the camera.
final class BasicRequest extends PermissionRequest {
  @override
  final PermissionKind kind;

  /// The request of [kind].
  const BasicRequest(this.kind);
}

/// The request of the location.
final class LocationRequest extends PermissionRequest {
  /// The precision asked for.
  final LocationPrecision precision;

  /// When the location is asked for.
  final LocationUse use;

  /// The request of the location with [precision], for [use].
  const LocationRequest({this.precision = LocationPrecision.precise, this.use = LocationUse.whileInUse});

  @override
  PermissionKind get kind => PermissionKind.location;
}

/// The request of the calendar.
final class CalendarRequest extends PermissionRequest {
  /// How much of the calendar is asked for.
  final CalendarAccess access;

  /// The request of the calendar with [access].
  const CalendarRequest({this.access = CalendarAccess.full});

  @override
  PermissionKind get kind => PermissionKind.calendar;
}

/// The request of the notifications.
final class NotificationsRequest extends PermissionRequest {
  /// How the notifications are asked for.
  final NotificationsAccess access;

  /// The request of the notifications with [access].
  const NotificationsRequest({this.access = NotificationsAccess.full});

  @override
  PermissionKind get kind => PermissionKind.notifications;
}

/// The request of Bluetooth.
final class BluetoothRequest extends PermissionRequest {
  /// What Bluetooth is asked for.
  final List<BluetoothUse> uses;

  /// The request of Bluetooth for [uses], scanning and connecting by
  /// default.
  const BluetoothRequest({this.uses = const [BluetoothUse.scan, BluetoothUse.connect]});

  @override
  PermissionKind get kind => PermissionKind.bluetooth;
}
