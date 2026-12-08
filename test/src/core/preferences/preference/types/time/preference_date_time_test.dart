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

import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time_or_null.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../../../support/preferences/preferences_support.dart';

void main() {
  group('PreferenceDateTime', () {
    test('keeps a date as UTC ISO 8601 and reads it back in UTC', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final lastSyncAt = PreferenceDateTimeOrNull(key: 'last_sync_at');
      final time = DateTime.utc(2026, 11, 28, 9, 30, 0, 0, 5);

      // Act
      await lastSyncAt.set(time.toLocal());

      // Assert
      expect(storage.values, {'last_sync_at': '"2026-11-28T09:30:00.000005Z"'});
      expect(lastSyncAt.value, time);
      expect(lastSyncAt.value!.isUtc, isTrue);
    });

    test('reads its default value in UTC', () async {
      // Arrange
      await loadPreferences();
      final time = DateTime(2026);
      final installedAt = PreferenceDateTime(
        key: 'installed_at',
        defaultValue: time,
      );

      // Act
      final value = installedAt.value;

      // Assert
      expect(value, time.toUtc());
      expect(value.isUtc, isTrue);
    });
  });
}
