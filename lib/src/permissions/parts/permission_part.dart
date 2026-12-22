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
import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/models/permission_setup_error.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/permissions/platform/supported_kinds.dart';
import 'package:flutter/foundation.dart';

/// Sends a request of a part to the queue of `Permissions`, which asks one
/// permission at a time.
@internal
typedef PermissionAsk = Future<PermissionStatus> Function(PermissionRequest request);

/// Opens the settings of a kind, or of the app when null.
@internal
typedef PermissionSettingsOpener = Future<bool> Function(PermissionKind? kind);

/// A permission of `Permissions`: its status, followed as the user changes
/// it, and the request of the system dialog.
///
/// ```dart
/// late final Observable<CameraAccess> cameraAccess = permissions.camera.status.map(accessOf);
///
/// Future<void> allowCamera() async {
///   final status = await permissions.camera.request();
///   if (!status.isAllowed) log.info(message: 'Camera refused.', data: {'status': status.name});
/// }
/// ```
abstract base class PermissionPart {
  /// The permission.
  final PermissionKind kind;

  final PermissionAsk _ask;

  final PermissionSettingsOpener _openSettings;

  final ObservableEnum<PermissionStatus> _status;

  final ObservableBoolean _isRationaleNeeded = ObservableBoolean();

  /// The part of [kind], whose requests go to [ask].
  @internal
  PermissionPart({required this.kind, required this._ask, required this._openSettings})
    : _status = ObservableEnum<PermissionStatus>(
        value: isPermissionSupported(kind) ? PermissionStatus.notDetermined : PermissionStatus.unavailable,
        values: PermissionStatus.values,
      );

  /// The status, read when the services start and again each time the app
  /// comes back to the foreground, after a request and after the settings.
  Observable<PermissionStatus> get status => _status.observable();

  /// Whether the app should explain why it needs the permission before it
  /// asks: never asked yet, or refused once on Android. The screen shows
  /// the reason, the row `permissions;<kind>_reason` of its strings, with a
  /// button that asks.
  Observable<bool> get isRationaleNeeded => _isRationaleNeeded.observable();

  /// Whether the platform the app runs on has this permission at all;
  /// [status] is [PermissionStatus.unavailable] where it does not.
  bool get isSupported => isPermissionSupported(kind);

  /// Asks the user, with the system dialog, and gives the status after the
  /// answer.
  ///
  /// It shows nothing and gives the status at once when the permission is
  /// already granted, permanently denied, restricted or unavailable.
  /// Requests wait for each other: the system shows one dialog at a time.
  ///
  /// Throws a [PermissionSetupError] when the native files of the app lack
  /// the permission: `fiber build` writes them.
  Future<PermissionStatus> request() => ask(PermissionRequest(kind: kind));

  /// Opens the page of the settings where the user changes this
  /// permission, the page of the app where the system has none; false
  /// when nothing could be opened, on the web or Linux.
  Future<bool> openSettings() => _openSettings(kind);

  /// Sends [request] to the queue of the permissions.
  @protected
  Future<PermissionStatus> ask(PermissionRequest request) => _ask(request);

  /// Whether [request] needs the system although the status is granted:
  /// asking for more than what is granted, such as a location always.
  @protected
  bool isEscalation(PermissionRequest request) => false;

  /// Whether [request] may show the system dialog now.
  @internal
  bool needsAsking(PermissionRequest request) => switch (_status.value) {
    PermissionStatus.permanentlyDenied || PermissionStatus.restricted || PermissionStatus.unavailable => false,
    PermissionStatus.granted || PermissionStatus.limited || PermissionStatus.provisional => isEscalation(request),
    PermissionStatus.denied || PermissionStatus.notDetermined => true,
  };

  /// Takes [state], read from the platform.
  @internal
  @mustCallSuper
  void apply(PermissionState state) {
    _status.value = isSupported ? state.status : PermissionStatus.unavailable;
    _isRationaleNeeded.value = isSupported && state.isRationaleNeeded;
  }
}

/// A permission without options, such as the camera.
final class BasicPermission extends PermissionPart {
  /// The part of [kind].
  @internal
  BasicPermission({required super.kind, required super.ask, required super.openSettings});
}
