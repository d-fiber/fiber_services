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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/permissions/platform/supported_kinds.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

List<PermissionKind> _supportedOn(TargetPlatform platform) {
  debugDefaultTargetPlatformOverride = platform;
  try {
    return [
      for (final kind in PermissionKind.values)
        if (isPermissionSupported(kind)) kind,
    ];
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  test('each platform has the permissions its system asks for', () {
    // Act
    final ios = _supportedOn(TargetPlatform.iOS);
    final macos = _supportedOn(TargetPlatform.macOS);
    final android = _supportedOn(TargetPlatform.android);
    final windows = _supportedOn(TargetPlatform.windows);

    // Assert
    expect(ios, containsAll([PermissionKind.tracking, PermissionKind.reminders, PermissionKind.motion]));
    expect(ios, isNot(contains(PermissionKind.exactAlarm)));
    expect(macos, containsAll([PermissionKind.reminders, PermissionKind.speech]));
    expect(macos, isNot(contains(PermissionKind.tracking)));
    expect(android, containsAll([PermissionKind.audioFiles, PermissionKind.exactAlarm, PermissionKind.biometrics]));
    expect(android, isNot(contains(PermissionKind.speech)));
    expect(windows, [
      PermissionKind.camera,
      PermissionKind.microphone,
      PermissionKind.location,
      PermissionKind.notifications,
    ]);
  });

  test('the setup error says which row to write and to run fiber build', () {
    // Arrange
    final error = PermissionSetupError(PermissionKind.savePhotos);

    // Act
    final message = '$error';

    // Assert
    expect(message, contains('fiber build'));
    expect(message, contains('permissions;save_photos_reason'));
  });
}
