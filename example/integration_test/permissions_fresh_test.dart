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
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:services/services.dart';

final bool _isAskingNothing =
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.linux || defaultTargetPlatform == TargetPlatform.windows);

/// Runs on a device where the app was never asked anything: the
/// permissions are read as the services start, and nothing is shown.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(FiberServices.initialize);

  testWidgets('the services start with the status of their permissions', skip: _isAskingNothing, (_) async {
    // Arrange
    final scan = Services.scan;

    // Act
    final camera = scan.camera.value;

    // Assert
    expect(camera, PermissionStatus.notDetermined);
    expect(scan.isCameraRationaleNeeded.value, isFalse);
  });

  testWidgets(
    'a request of a permission missing from the native files throws before the system is asked',
    skip: _isAskingNothing,
    (_) async {
      // Arrange
      final contacts = Permissions.instance.contacts;

      // Act
      Future<PermissionStatus> act() => contacts.request();

      // Assert
      await expectLater(act(), throwsA(isA<PermissionSetupError>()));
    },
  );
}
