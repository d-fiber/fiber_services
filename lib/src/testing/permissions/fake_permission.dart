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

import 'package:fiber_services/src/permissions/models/location_precision.dart';
import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/testing/support/fake_member_missing_error.dart';
import 'package:meta/meta.dart';

/// One permission of `FakePermissions`: its state, set by the test, and
/// the answers of the user to the requests of the services.
///
/// ```dart
/// bed.permissions.camera
///   ..status = PermissionStatus.notDetermined
///   ..answers = [PermissionStatus.granted];
///
/// await Services.scan.scan.allowCamera();
///
/// expect(bed.permissions.camera.requests, hasLength(1));
/// ```
final class FakePermission {
  /// The permission.
  final PermissionKind kind;

  final void Function(PermissionState state) _onChanged;

  PermissionStatus _status = PermissionStatus.notDetermined;

  /// Whether the services should explain before they ask; false by
  /// default.
  bool isRationaleNeeded = false;

  /// The answers of the user, one per request, in order.
  List<PermissionStatus> answers = const [];

  /// The answer to each request, instead of [answers], when set.
  PermissionStatus Function(PermissionRequest request)? onRequest;

  /// The precision a granted location reports, precise by default.
  LocationPrecision precision = LocationPrecision.precise;

  /// Whether a granted location reports always.
  bool isAlways = false;

  /// Whether a granted calendar reports writing only.
  bool isWriteOnly = false;

  /// Whether the native files of the app hold the permission; false makes
  /// the next request throw a `PermissionSetupError`.
  bool isSetUp = true;

  /// Whether the settings can be opened; true by default.
  bool isSettingsOpenable = true;

  final List<PermissionRequest> _requests = [];

  int _settingsOpenings = 0;

  int _answered = 0;

  /// The fake of [kind], telling [_onChanged] of each change made by the
  /// test.
  @internal
  FakePermission({required this.kind, required this._onChanged});

  /// The status the device reports, [PermissionStatus.notDetermined] by
  /// default. Setting it tells the services at once, as a change in the
  /// settings would.
  PermissionStatus get status => _status;

  set status(PermissionStatus status) {
    _status = status;
    _onChanged(state);
  }

  /// The requests the services made, in order.
  List<PermissionRequest> get requests => List.unmodifiable(_requests);

  /// How many times the services opened the settings of this permission.
  int get settingsOpenings => _settingsOpenings;

  /// The state the fake reports now.
  @internal
  PermissionState get state => PermissionState(
    kind: kind,
    status: _status,
    isRationaleNeeded: isRationaleNeeded,
    precision: precision,
    isAlways: isAlways,
    isWriteOnly: isWriteOnly,
    isSetUp: isSetUp,
  );

  /// Records [request] and answers it with [onRequest] or the next of
  /// [answers].
  ///
  /// Throws a [FakeMemberMissingError] when no answer is left.
  @internal
  PermissionState answer(PermissionRequest request) {
    _requests.add(request);
    if (!isSetUp) return state;
    final answer = onRequest;
    if (answer != null) {
      _status = answer(request);
    } else if (_answered < answers.length) {
      _status = answers[_answered++];
    } else {
      throw FakeMemberMissingError(fake: 'FakePermissions.${kind.name}', member: 'answers');
    }
    if (request.precision case final LocationPrecision asked) precision = asked;
    isAlways = isAlways || request.isAlways;
    isWriteOnly = request.isWriteOnly;
    isRationaleNeeded = _status == PermissionStatus.denied;
    return state;
  }

  /// Counts an opening of the settings.
  @internal
  bool openSettings() {
    _settingsOpenings++;
    return isSettingsOpenable;
  }
}
