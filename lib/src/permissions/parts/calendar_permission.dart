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

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/permissions/models/calendar_access.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/parts/permission_part.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:meta/meta.dart';

/// The calendar, in full or for writing events only.
///
/// ```dart
/// Future<bool> allowAddingDelivery() async =>
///     (await permissions.calendar.request(access: CalendarAccess.writeOnly)).isAllowed;
/// ```
final class CalendarPermission extends PermissionPart {
  final ObservableBoolean _isWriteOnly = ObservableBoolean();

  /// The part of the calendar.
  @internal
  CalendarPermission({required super.ask, required super.openSettings}) : super(kind: .calendar);

  /// Whether the calendar is granted for writing only.
  Observable<bool> get isWriteOnly => _isWriteOnly.observable();

  /// Asks for the calendar with [access], and gives the status after the
  /// answer. Asking in full after writing only asks again. [access] must be
  /// a constant: the build reads it.
  @override
  Future<PermissionStatus> request({CalendarAccess access = CalendarAccess.full}) =>
      ask(CalendarRequest(access: access));

  @override
  bool isEscalation(PermissionRequest request) =>
      request is CalendarRequest && request.access == CalendarAccess.full && _isWriteOnly.value;

  @override
  void apply(PermissionState state) {
    super.apply(state);
    _isWriteOnly.value = state.status.isAllowed && state.isWriteOnly;
  }
}
