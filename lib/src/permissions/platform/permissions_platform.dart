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

import 'package:fiber_services/src/permissions/models/permission_kind.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:meta/meta.dart';

/// Where the permissions are read and asked: the native code, the browser,
/// or the fake of the tests.
@internal
abstract interface class PermissionsPlatform {
  /// The state of [kind] now, without asking the user.
  Future<PermissionState> read(PermissionKind kind);

  /// Asks the user for [request], and gives the state after the answer.
  Future<PermissionState> request(PermissionRequest request);

  /// Lets the user add photos or contacts to a limited access, and gives
  /// the state after.
  Future<PermissionState> selectMore(PermissionKind kind);

  /// Opens the page of the settings of [kind], or of the app when null;
  /// false when nothing could be opened.
  Future<bool> openSettings({PermissionKind? kind});

  /// Each state that changed without a request, such as after a visit to
  /// the settings, for the kinds given to [follow].
  Stream<PermissionState> get changes;

  /// Starts reading [kinds] again each time the app comes back to the
  /// foreground.
  void follow(List<PermissionKind> kinds);
}
