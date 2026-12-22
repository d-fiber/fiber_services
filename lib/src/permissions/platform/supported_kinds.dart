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
import 'package:flutter/foundation.dart';

/// Whether the platform the app runs on has [kind]. It follows
/// `debugDefaultTargetPlatformOverride` in the tests.
@internal
bool isPermissionSupported(PermissionKind kind) {
  const everywhere = [
    PermissionKind.camera,
    PermissionKind.microphone,
    PermissionKind.location,
    PermissionKind.notifications,
  ];
  if (kIsWeb || everywhere.contains(kind)) return everywhere.contains(kind);
  final platform = defaultTargetPlatform;
  final isApple = platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  final isAndroid = platform == TargetPlatform.android;
  return switch (kind) {
    PermissionKind.photos ||
    PermissionKind.savePhotos ||
    PermissionKind.contacts ||
    PermissionKind.calendar => isApple || isAndroid,
    PermissionKind.bluetooth => isApple || isAndroid,
    PermissionKind.audioFiles || PermissionKind.exactAlarm => isAndroid,
    PermissionKind.reminders || PermissionKind.speech => isApple,
    PermissionKind.motion || PermissionKind.biometrics => isAndroid || platform == TargetPlatform.iOS,
    PermissionKind.tracking => platform == TargetPlatform.iOS,
    PermissionKind.camera ||
    PermissionKind.microphone ||
    PermissionKind.location ||
    PermissionKind.notifications => true,
  };
}
