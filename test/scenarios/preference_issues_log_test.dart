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
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/startup/startup_services.g.dart';

void main() {
  tearDown(FiberServices.dispose);

  test(
    'an encrypted preference whose key was lost is written to the logs',
    () async {
      // Arrange
      final storage = MemoryPreferencesStorage({
        'token': 'encrypted:v1:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
        'theme': '"dark"',
      });

      // Act
      await FiberServices.initialize(
        logan: const LoganOptions(printToConsole: false),
        database: sqlite3.openInMemory(),
        keys: MemoryKeyStore(),
        loganDevice: const LoganDeviceSource.none(),
        analytikaDevice: const AnalytikaDeviceSource.none(),
        preferences: storage,
      );

      // Assert
      final entry = Logan.logs.latest(1).value.single;
      expect(entry.severity, LogSeverity.warning);
      expect(entry.message, contains('token'));
      expect(entry.data, {'issue': 'PreferenceValueKeyLost'});
      expect(storage.values.keys, unorderedEquals(['token', 'theme']));
    },
  );

  test('a launch without encrypted preferences writes no warning', () async {
    // Arrange
    final storage = MemoryPreferencesStorage({'theme': '"dark"'});

    // Act
    await FiberServices.initialize(
      logan: const LoganOptions(printToConsole: false),
      database: sqlite3.openInMemory(),
      keys: MemoryKeyStore(),
      loganDevice: const LoganDeviceSource.none(),
      analytikaDevice: const AnalytikaDeviceSource.none(),
      preferences: storage,
    );

    // Assert
    final warnings = Logan.logs
        .latest(50)
        .value
        .where((entry) => entry.severity == LogSeverity.warning);
    expect(warnings, isEmpty);
  });
}
