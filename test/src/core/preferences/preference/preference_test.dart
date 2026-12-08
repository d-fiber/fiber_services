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

import 'package:fiber_observable/observable.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/store/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/preferences/preferences_support.dart';

void main() {
  group('a key', () {
    test('that is empty is refused', () {
      // Arrange
      const key = '  ';

      // Act
      PreferenceString declare() => PreferenceString(key: key);

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidKeyError>()));
    });

    test(
      'used by two types of preference is refused on the second read',
      () async {
        // Arrange
        await loadPreferences();
        final count = PreferenceInt(key: 'shared_key');
        final name = PreferenceString(key: 'shared_key');
        count.value;

        // Act
        String read() => name.value;

        // Assert
        expect(
          read,
          throwsA(
            isA<PreferenceKeyConflictError>()
                .having((error) => error.first, 'first', PreferenceInt)
                .having((error) => error.second, 'second', PreferenceString),
          ),
        );
      },
    );

    test('used by two preferences of the same type is shared', () async {
      // Arrange
      await loadPreferences();
      final first = PreferenceString(key: 'user_name');
      final second = PreferenceString(key: 'user_name');

      // Act
      await first.set('Ada');

      // Assert
      expect(second.value, 'Ada');
    });
  });

  group('a preference', () {
    test('reads its default value while nothing is kept', () async {
      // Arrange
      await loadPreferences();
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');

      // Act
      final value = accepted.value;

      // Assert
      expect(value, isFalse);
      expect(accepted.isStored, isFalse);
    });

    test('reads what the storage kept at load', () async {
      // Arrange
      await loadPreferences(
        MemoryPreferencesStorage({'legal_conditions_accepted': 'true'}),
      );
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');

      // Act
      final value = accepted.value;

      // Assert
      expect(value, isTrue);
    });

    test('reads its default value when the text kept is not JSON', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'count': '{oops'}));
      final count = PreferenceInt(key: 'count', defaultValue: 3);

      // Act
      final value = count.value;

      // Assert
      expect(value, 3);
    });

    test(
      'reads its default value when the JSON kept is of another type',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'count': '"three"'}));
        final count = PreferenceInt(key: 'count', defaultValue: 3);

        // Act
        final value = count.value;

        // Assert
        expect(value, 3);
      },
    );

    test('set keeps the value as JSON in the storage', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final name = PreferenceString(key: 'user_name');

      // Act
      final saved = await name.set('Ada');

      // Assert
      expect(saved, isTrue);
      expect(name.value, 'Ada');
      expect(storage.values, {'user_name': '"Ada"'});
    });

    test(
      'set returns false and emits nothing when the storage fails',
      () async {
        // Arrange
        await loadPreferences(FailingPreferencesStorage());
        final name = PreferenceString(key: 'user_name');
        final emitted = <String>[];
        name.stream.listen(emitted.add);
        await pumpEventQueue();

        // Act
        final saved = await name.set('Ada');
        await pumpEventQueue();

        // Assert
        expect(saved, isFalse);
        expect(name.value, '');
        expect(emitted, ['']);
      },
    );

    test('set of the value now neither writes nor emits', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');
      final emitted = <bool>[];
      accepted.stream.listen(emitted.add);
      await pumpEventQueue();

      // Act
      final saved = await accepted.set(false);
      await pumpEventQueue();

      // Assert
      expect(saved, isTrue);
      expect(storage.values, isEmpty);
      expect(emitted, [false]);
    });

    test('stream gives the value now, then each value kept', () async {
      // Arrange
      await loadPreferences();
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');
      final emitted = <bool>[];
      accepted.stream.listen(emitted.add);
      await pumpEventQueue();

      // Act
      await accepted.update((value) => !value);
      await accepted.update((value) => !value);
      await pumpEventQueue();

      // Assert
      expect(emitted, [false, true, false]);
    });

    test('reset removes the value and emits the default value', () async {
      // Arrange
      final storage = MemoryPreferencesStorage({'count': '5'});
      await loadPreferences(storage);
      final count = PreferenceInt(key: 'count');
      final emitted = <int>[];
      count.stream.listen(emitted.add);
      await pumpEventQueue();

      // Act
      final reset = await count.reset();
      await pumpEventQueue();

      // Assert
      expect(reset, isTrue);
      expect(count.value, 0);
      expect(storage.values, isEmpty);
      expect(emitted, [5, 0]);
    });

    test('reset of a value equal to the default emits nothing', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'count': '0'}));
      final count = PreferenceInt(key: 'count');
      final emitted = <int>[];
      count.stream.listen(emitted.add);
      await pumpEventQueue();

      // Act
      await count.reset();
      await pumpEventQueue();

      // Assert
      expect(count.isStored, isFalse);
      expect(emitted, [0]);
    });

    test('update keeps what the change makes of the value', () async {
      // Arrange
      await loadPreferences();
      final name = PreferenceString(key: 'user_name', defaultValue: 'ada');

      // Act
      await name.update((name) => name.toUpperCase());

      // Assert
      expect(name.value, 'ADA');
    });

    test('derives like any observable', () async {
      // Arrange
      await loadPreferences();
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');
      final count = PreferenceInt(key: 'launch_count');
      final canStart = Combined.of2(
        a: accepted,
        b: count,
        combine: (a, b) => a && b > 0,
      );
      final isRefused = accepted.map((accepted) => !accepted);

      // Act
      await accepted.set(true);
      await count.update((value) => value + 1);
      await pumpEventQueue();

      // Assert
      expect(canStart.value, isTrue);
      expect(isRefused.value, isFalse);
    });

    test('stream ends when the preferences are unloaded', () async {
      // Arrange
      await PreferencesStore.load(
        open: () async => MemoryPreferencesStorage(),
        vault: ValueVault(null),
      );
      final accepted = PreferenceBoolean(key: 'legal_conditions_accepted');
      var isDone = false;
      accepted.stream.listen(null, onDone: () => isDone = true);
      await pumpEventQueue();

      // Act
      await PreferencesStore.unload();
      await pumpEventQueue();

      // Assert
      expect(isDone, isTrue);
      expect(
        () => accepted.value,
        throwsA(isA<PreferencesNotInitializedError>()),
      );
    });

    test('a value kept survives a restart of the app', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      final count = PreferenceInt(key: 'launch_count');
      await PreferencesStore.load(
        open: () async => storage,
        vault: ValueVault(null),
      );
      await count.update((value) => value + 1);
      await PreferencesStore.unload();

      // Act
      await loadPreferences(storage);

      // Assert
      expect(count.value, 1);
    });
  });
}
