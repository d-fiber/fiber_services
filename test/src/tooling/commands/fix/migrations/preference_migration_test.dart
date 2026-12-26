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

import 'dart:io';

import 'package:fiber_services/src/tooling/commands/fix/migrations/preference_migration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isOnByDefault of a PreferenceBoolean becomes defaultValue', () {
    // Arrange
    const source = '''
final PreferenceBoolean _isOn = PreferenceBoolean(key: 'is_on', isOnByDefault: true);
final PreferenceBoolean _isShown = PreferenceBoolean(key: 'is_shown', isEncrypted: true, isOnByDefault: false);
final PreferenceString _name = PreferenceString(key: 'name');
''';

    // Act
    final migrated = PreferenceMigration.migrate(source);

    // Assert
    expect(migrated, '''
final PreferenceBoolean _isOn = PreferenceBoolean(key: 'is_on', defaultValue: true);
final PreferenceBoolean _isShown = PreferenceBoolean(key: 'is_shown', isEncrypted: true, defaultValue: false);
final PreferenceString _name = PreferenceString(key: 'name');
''');
  });

  test('an isOnByDefault of another call is kept', () {
    // Arrange
    const source = 'final toggle = Toggle(isOnByDefault: true);\n';

    // Act
    final migrated = PreferenceMigration.migrate(source);

    // Assert
    expect(migrated, source);
  });

  test('a package has its hand-written files migrated, and its generated ones left alone', () {
    // Arrange
    final root = Directory.systemTemp.createTempSync('preference_migration');
    addTearDown(() => root.deleteSync(recursive: true));
    const before = "final PreferenceBoolean _isOn = PreferenceBoolean(key: 'is_on', isOnByDefault: true);\n";
    final written = File('${root.path}/lib/src/settings.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(before);
    final generated = File('${root.path}/lib/gen/settings.g.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(before);

    // Act
    final isChanged = PreferenceMigration(root).run();
    final isChangedAgain = PreferenceMigration(root).run();

    // Assert
    expect(isChanged, isTrue);
    expect(isChangedAgain, isFalse);
    expect(written.readAsStringSync(), contains('defaultValue: true'));
    expect(generated.readAsStringSync(), before);
  });
}
