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
import 'package:fiber_services/src/permissions/models/permission_status.dart';
import 'package:fiber_services/src/permissions/parts/permission_part.dart';
import 'package:fiber_services/src/permissions/platform/permission_request.dart';
import 'package:meta/meta.dart';

/// Bluetooth devices: one permission on Apple platforms, one per use on
/// Android 12 and later.
///
/// ```dart
/// Future<bool> allowPrinter() async => (await permissions.bluetooth.request()).isAllowed;
/// ```
final class BluetoothPermission extends PermissionPart {
  /// The part of Bluetooth.
  @internal
  BluetoothPermission({required super.ask, required super.openSettings}) : super(kind: .bluetooth);

  /// Asks for [uses], scanning and connecting by default, and gives the
  /// status after the answer. [uses] must be a constant list: the build
  /// reads it, and writes `BLUETOOTH_ADVERTISE` only for an app that
  /// advertises.
  @override
  Future<PermissionStatus> request({List<BluetoothUse> uses = const [BluetoothUse.scan, BluetoothUse.connect]}) =>
      ask(PermissionRequest(kind: kind, uses: uses));
}
