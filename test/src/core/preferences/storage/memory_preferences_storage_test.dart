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

import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MemoryPreferencesStorage', () {
    test('reads back what it kept and forgets a deleted key', () async {
      // Arrange
      final storage = MemoryPreferencesStorage({'theme': '"dark"'});

      // Act
      await storage.write(key: 'launch_count', json: '2');
      await storage.delete('theme');

      // Assert
      expect(await storage.readAll(), {'launch_count': '2'});
    });

    test('keeps its values once closed, as across a restart', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await storage.write(key: 'launch_count', json: '1');

      // Act
      await storage.close();

      // Assert
      expect(storage.values, {'launch_count': '1'});
    });

    test('clear forgets every key', () async {
      // Arrange
      final storage = MemoryPreferencesStorage({'a': '1', 'b': '2'});

      // Act
      await storage.clear();

      // Assert
      expect(storage.values, isEmpty);
    });
  });
}
