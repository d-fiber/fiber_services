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
import 'package:fiber_services/src/permissions/platform/permissions_platform.dart';
import 'package:meta/meta.dart';

/// The permissions of Windows and Linux, where a desktop app outside a
/// package or a sandbox asks nothing: every supported permission is
/// granted.
@internal
final class UncontrolledPermissionsPlatform implements PermissionsPlatform {
  /// The permissions of a desktop app outside a sandbox.
  const UncontrolledPermissionsPlatform();

  @override
  Stream<PermissionState> get changes => const Stream<PermissionState>.empty();

  @override
  Future<PermissionState> read(PermissionKind kind) async =>
      PermissionState(kind: kind, status: PermissionStatus.granted, precision: LocationPrecision.precise);

  @override
  Future<PermissionState> request(PermissionRequest request) => read(request.kind);

  @override
  Future<PermissionState> selectMore(PermissionKind kind) => read(kind);

  @override
  Future<bool> openSettings({PermissionKind? kind}) async => false;

  @override
  void follow(List<PermissionKind> kinds) {}
}
