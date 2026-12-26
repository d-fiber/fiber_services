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
import 'package:fiber_services/src/permissions/models/location_precision.dart';
import 'package:fiber_services/src/permissions/models/location_use.dart';
import 'package:fiber_services/src/permissions/models/permission_setup_error.dart';
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/parts/permission_part.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:meta/meta.dart';

/// The location of the device: approximate or precise, while the app is
/// used or always.
///
/// ```dart
/// Future<bool> allowNearby() async =>
///     (await permissions.location.request(precision: LocationPrecision.approximate)).isAllowed;
///
/// Future<bool> allowArrivalAlerts() async =>
///     (await permissions.location.request(use: LocationUse.always)).isAllowed;
/// ```
///
/// The options must be constants: the build reads them to write the
/// native files, such as `ACCESS_BACKGROUND_LOCATION` for
/// `use: LocationUse.always`.
final class LocationPermission extends PermissionPart {
  final ObservableEnumOrNull<LocationPrecision> _precision = ObservableEnumOrNull<LocationPrecision>(
    values: LocationPrecision.values,
  );

  final ObservableBoolean _isAlways = ObservableBoolean();

  /// The part of the location.
  @internal
  LocationPermission({required super.ask, required super.openSettings}) : super(kind: .location);

  /// The precision granted, null while none is.
  Observable<LocationPrecision?> get precision => _precision.observable();

  /// Whether the location is granted always, and not only while the app is
  /// used.
  Observable<bool> get isAlways => _isAlways.observable();

  /// Asks for the location with [precision], for [use], and gives the
  /// status after the answer.
  ///
  /// Asking always from nothing asks while in use first, then always, as
  /// the systems require: a second dialog on iOS, the page of the settings
  /// on Android 11 and later. Asking precise after approximate asks again
  /// for the precise location: for the session only on iOS.
  ///
  /// Throws a [PermissionSetupError] when the native files lack what the
  /// options need.
  @override
  Future<PermissionStatus> request({LocationPrecision precision = .precise, LocationUse use = .whileInUse}) =>
      ask(LocationRequest(precision: precision, use: use));

  @override
  bool isEscalation(PermissionRequest request) => switch (request) {
    LocationRequest(:final precision, :final use) =>
      (use == LocationUse.always && !_isAlways.value) ||
          (precision == LocationPrecision.precise && _precision.value != LocationPrecision.precise),
    _ => false,
  };

  @override
  void apply(PermissionState state) {
    super.apply(state);
    _precision.value = state.status.isAllowed ? state.precision : null;
    _isAlways.value = state.status.isAllowed && state.isAlways;
  }
}
