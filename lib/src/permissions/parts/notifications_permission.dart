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

import 'package:fiber_services/src/permissions/models/notifications_access.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/parts/permission_part.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:meta/meta.dart';

/// Showing notifications: a dialog on iOS, macOS, Android 13 and later and
/// the web; allowed by default on older Android.
///
/// ```dart
/// Future<void> startQuietly() async {
///   if (permissions.notifications.status.value != PermissionStatus.notDetermined) return;
///   await permissions.notifications.request(access: NotificationsAccess.provisional);
/// }
/// ```
final class NotificationsPermission extends PermissionPart {
  /// The part of the notifications.
  @internal
  NotificationsPermission({required super.ask, required super.openSettings}) : super(kind: .notifications);

  /// Asks to show notifications with [access], quietly and without a
  /// dialog for [NotificationsAccess.provisional] (iOS; the full dialog
  /// elsewhere), and gives the status after the answer. Asking in full
  /// after a provisional access shows the dialog.
  @override
  Future<PermissionStatus> request({NotificationsAccess access = NotificationsAccess.full}) =>
      ask(NotificationsRequest(access: access));

  @override
  bool isEscalation(PermissionRequest request) =>
      request is NotificationsRequest &&
      request.access == NotificationsAccess.full &&
      status.value == PermissionStatus.provisional;
}
