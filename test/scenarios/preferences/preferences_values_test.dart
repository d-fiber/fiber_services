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

import 'dart:async';

import 'package:fiber_services/src/core/preferences/encryption/value_vault.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/store/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/preferences/preferences_support.dart';

enum _Theme { system, light, dark }

enum _Single { only }

final class _Filters {
  final String query;

  const _Filters(this.query);
}

void main() {
  group('every type', () {
    test('reads its default value while nothing is kept', () async {
      // Arrange
      await loadPreferences();

      // Act
      final values = [
        PreferenceBoolean(key: 'b').value,
        PreferenceInt(key: 'i', defaultValue: 7).value,
        PreferenceDouble(key: 'd', defaultValue: 1.5).value,
        PreferenceString(key: 's', defaultValue: 'x').value,
        PreferenceStringList(key: 'l', defaultValue: const ['a']).value,
        PreferenceEnumeration(
          key: 'e',
          defaultValue: _Theme.dark,
          values: _Theme.values,
        ).value,
        PreferenceDateTime(key: 't', defaultValue: DateTime.utc(2020)).value,
        PreferenceDuration(
          key: 'u',
          defaultValue: const Duration(seconds: 3),
        ).value,
        PreferenceStringOrNull(key: 'n').value,
      ];

      // Assert
      expect(values, [
        false,
        7,
        1.5,
        'x',
        ['a'],
        _Theme.dark,
        DateTime.utc(2020),
        const Duration(seconds: 3),
        null,
      ]);
    });

    test('keeps what was set across a restart on the same storage', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await PreferencesStore.load(
        open: () async => storage,
        vault: ValueVault(null),
      );
      await PreferenceBoolean(key: 'b').set(true);
      await PreferenceInt(key: 'i').set(-42);
      await PreferenceDouble(key: 'd').set(0.1);
      await PreferenceString(key: 's').set('text');
      await PreferenceStringList(key: 'l').set(['a', 'b']);
      await PreferenceEnumeration(
        key: 'e',
        defaultValue: _Theme.system,
        values: _Theme.values,
      ).set(_Theme.light);
      await PreferenceDateTimeOrNull(key: 't').set(DateTime.utc(2024, 2, 29));
      await PreferenceDuration(key: 'u').set(const Duration(microseconds: -5));
      await Preferences.dispose();

      // Act
      await loadPreferences(storage);

      // Assert
      expect(PreferenceBoolean(key: 'b').value, isTrue);
      expect(PreferenceInt(key: 'i').value, -42);
      expect(PreferenceDouble(key: 'd').value, 0.1);
      expect(PreferenceString(key: 's').value, 'text');
      expect(PreferenceStringList(key: 'l').value, ['a', 'b']);
      expect(
        PreferenceEnumeration(
          key: 'e',
          defaultValue: _Theme.system,
          values: _Theme.values,
        ).value,
        _Theme.light,
      );
      expect(
        PreferenceDateTimeOrNull(key: 't').value,
        DateTime.utc(2024, 2, 29),
      );
      expect(
        PreferenceDuration(key: 'u').value,
        const Duration(microseconds: -5),
      );
    });

    test('a nullable preference set to null forgets its key', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final url = PreferenceStringOrNull(key: 'url');
      await url.set('/jobs/42');

      // Act
      await url.set(null);

      // Assert
      expect(url.value, isNull);
      expect(url.isStored, isFalse);
      expect(storage.values, isNot(contains('url')));
    });

    test('reset forgets the key and gives the default value back', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final count = PreferenceInt(key: 'count', defaultValue: 3);
      await count.set(9);

      // Act
      await count.reset();

      // Assert
      expect(count.value, 3);
      expect(storage.values, isEmpty);
    });

    test(
      'setting the default value while nothing is kept keeps nothing',
      () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await loadPreferences(storage);
        final dark = PreferenceBoolean(key: 'dark');

        // Act
        final saved = await dark.set(false);

        // Assert
        expect(saved, isTrue);
        expect(dark.isStored, isFalse);
        expect(storage.values, isEmpty);
      },
    );
  });

  group('a value kept by another version', () {
    test(
      'a text kept where an int is expected reads the default value',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'count': '"three"'}));

        // Act
        final count = PreferenceInt(key: 'count', defaultValue: 1).value;

        // Assert
        expect(count, 1);
      },
    );

    test(
      'a double kept where an int is expected reads the default value',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'count': '2.5'}));

        // Act
        final count = PreferenceInt(key: 'count').value;

        // Assert
        expect(count, 0);
      },
    );

    test(
      'a whole number kept where a double is expected reads as a double',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'scale': '2'}));

        // Act
        final scale = PreferenceDouble(key: 'scale').value;

        // Assert
        expect(scale, 2.0);
      },
    );

    test('a text that is not JSON reads the default value', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'name': 'not json'}));

      // Act
      final name = PreferenceString(key: 'name', defaultValue: 'none');

      // Assert
      expect(name.value, 'none');
      expect(name.isStored, isFalse);
    });

    test('a JSON null reads as nothing kept', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'name': 'null'}));

      // Act
      final name = PreferenceStringOrNull(key: 'name');

      // Assert
      expect(name.value, isNull);
      expect(name.isStored, isFalse);
    });

    test('a list that holds something else than texts reads the default '
        'value', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'tags': '["a", 2]'}));

      // Act
      final tags = PreferenceStringList(key: 'tags').value;

      // Assert
      expect(tags, isEmpty);
    });

    test(
      'an enum value renamed or removed since reads the default value',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'theme': '"sepia"'}));

        // Act
        final theme = PreferenceEnumeration(
          key: 'theme',
          defaultValue: _Theme.system,
          values: _Theme.values,
        );

        // Assert
        expect(theme.value, _Theme.system);
      },
    );

    test('a nullable enum whose value was removed reads null', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'theme': '"sepia"'}));

      // Act
      final theme = PreferenceEnumerationOrNull(
        key: 'theme',
        values: _Theme.values,
      );

      // Assert
      expect(theme.value, isNull);
    });

    test(
      'an int out of the bounds declared since reads the nearest bound',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'volume': '150'}));

        // Act
        final volume = PreferenceInt(key: 'volume', min: 0, max: 100);

        // Assert
        expect(volume.value, 100);
      },
    );

    test('an object whose fields changed reads the default value', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'filters': '{"q": 1}'}));

      // Act
      final filters = PreferenceObject(
        key: 'filters',
        defaultValue: const _Filters(''),
        toJson: (filters) => {'query': filters.query},
        fromJson: (json) =>
            _Filters((json as Map<String, Object?>)['query']! as String),
      );

      // Assert
      expect(filters.value.query, '');
    });

    test('a date that is not ISO 8601 reads the default value', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'at': '"yesterday"'}));

      // Act
      final at = PreferenceDateTime(
        key: 'at',
        defaultValue: DateTime.utc(2000),
      );

      // Assert
      expect(at.value, DateTime.utc(2000));
    });
  });

  group('extreme values', () {
    test('a text of a million characters is kept whole', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final text = 'a' * 1000000;
      final note = PreferenceString(key: 'note');

      // Act
      final saved = await note.set(text);

      // Assert
      expect(saved, isTrue);
      expect(note.value, hasLength(1000000));
      expect(storage.values['note'], hasLength(1000002));
    });

    test('a key and a value outside ASCII are kept as they are', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final city = PreferenceString(key: 'ville_préférée_東京');

      // Act
      await city.set('Zürich "quoted" \n new line');

      // Assert
      expect(city.value, 'Zürich "quoted" \n new line');
      expect(storage.values.keys.single, 'ville_préférée_東京');
    });

    test('an int larger than a double holds exactly is kept exactly', () async {
      // Arrange
      await loadPreferences();
      final big = PreferenceInt(key: 'big');
      const value = (1 << 53) + 1;

      // Act
      await big.set(value);

      // Assert
      expect(big.value, value);
    });

    test(
      'a double that is not a number or infinite is kept and read back',
      () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await PreferencesStore.load(
          open: () async => storage,
          vault: ValueVault(null),
        );
        await PreferenceDouble(key: 'nan').set(double.nan);
        await PreferenceDouble(key: 'up').set(double.infinity);
        await PreferenceDouble(key: 'down').set(double.negativeInfinity);
        await Preferences.dispose();

        // Act
        await loadPreferences(storage);

        // Assert
        expect(PreferenceDouble(key: 'nan').value, isNaN);
        expect(PreferenceDouble(key: 'up').value, double.infinity);
        expect(PreferenceDouble(key: 'down').value, double.negativeInfinity);
      },
    );

    test('NaN set twice is written once', () async {
      // Arrange
      final values = <double>[];
      await loadPreferences();
      final ratio = PreferenceDouble(key: 'ratio');
      final subscription = ratio.stream.listen(values.add);
      await ratio.set(double.nan);

      // Act
      await ratio.set(double.nan);

      // Assert
      await subscription.cancel();
      expect(values, hasLength(2));
    });

    test('NaN set on a bounded double reads its default value', () async {
      // Arrange
      await loadPreferences();
      final scale = PreferenceDouble(
        key: 'scale',
        defaultValue: 1,
        min: 0,
        max: 2,
      );

      // Act
      await scale.set(double.nan);

      // Assert
      expect(scale.value, 1);
    });

    test(
      'a date set in local time reads back in UTC, the same moment',
      () async {
        // Arrange
        await loadPreferences();
        final at = PreferenceDateTimeOrNull(key: 'at');
        final local = DateTime(2024, 6, 1, 12, 30);

        // Act
        await at.set(local);

        // Assert
        expect(at.value!.isUtc, isTrue);
        expect(at.value!.isAtSameMomentAs(local), isTrue);
      },
    );

    test('a list read back cannot be changed in place', () async {
      // Arrange
      await loadPreferences();
      final tags = PreferenceStringList(key: 'tags');
      await tags.set(['a']);

      // Act
      void change() => tags.value.add('b');

      // Assert
      expect(change, throwsUnsupportedError);
    });
  });

  group('declarations refused', () {
    test('a key made of white space', () {
      // Arrange
      const key = ' \t';

      // Act
      PreferenceBoolean declare() => PreferenceBoolean(key: key);

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidKeyError>()));
    });

    test('a min greater than its max', () {
      // Arrange
      const key = 'volume';

      // Act
      PreferenceInt declare() => PreferenceInt(key: key, min: 10, max: 1);

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidBoundsError>()));
    });

    test('a default value out of its bounds', () {
      // Arrange
      const key = 'scale';

      // Act
      PreferenceDouble declare() => PreferenceDouble(key: key, min: 1, max: 2);

      // Assert
      expect(
        declare,
        throwsA(
          isA<PreferenceInvalidBoundsError>().having(
            (error) => error.toString(),
            'message',
            contains('defaultValue: 0.0'),
          ),
        ),
      );
    });

    test('a bound that is not a number', () {
      // Arrange
      const key = 'scale';

      // Act
      PreferenceDouble declare() =>
          PreferenceDouble(key: key, defaultValue: 1, max: double.nan);

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidBoundsError>()));
    });

    test('an enumeration without values', () {
      // Arrange
      const values = <_Theme>[];

      // Act
      PreferenceEnumerationOrNull<_Theme> declare() =>
          PreferenceEnumerationOrNull(key: 'theme', values: values);

      // Assert
      expect(declare, throwsA(isA<PreferenceInvalidValuesError>()));
    });

    test('an enumeration whose default value is not among its values', () {
      // Arrange
      const values = [_Theme.light, _Theme.dark];

      // Act
      PreferenceEnumeration<_Theme> declare() => PreferenceEnumeration(
        key: 'theme',
        defaultValue: _Theme.system,
        values: values,
      );

      // Assert
      expect(
        declare,
        throwsA(
          isA<PreferenceInvalidValuesError>().having(
            (error) => error.message,
            'message',
            contains('not among its values'),
          ),
        ),
      );
    });

    test('an object whose toJson gives null is refused on set', () async {
      // Arrange
      await loadPreferences();
      final filters = PreferenceObjectOrNull<_Filters>(
        key: 'filters',
        toJson: (filters) => null,
        fromJson: (json) => _Filters('$json'),
      );

      // Act
      final saved = filters.set(const _Filters('q'));

      // Assert
      await expectLater(saved, throwsA(isA<PreferenceNotEncodableError>()));
      expect(filters.isStored, isFalse);
    });

    test('an object whose toJson gives something that is not JSON is refused '
        'on set, naming what was refused', () async {
      // Arrange
      await loadPreferences();
      final filters = PreferenceObject(
        key: 'filters',
        defaultValue: const _Filters(''),
        toJson: (filters) => {'at': DateTime(2020)},
        fromJson: (json) => const _Filters(''),
      );

      // Act
      final saved = filters.set(const _Filters('q'));

      // Assert
      await expectLater(
        saved,
        throwsA(
          isA<PreferenceNotEncodableError>().having(
            (error) => error.unsupportedType,
            'unsupportedType',
            DateTime,
          ),
        ),
      );
    });

    test('two preferences of different types on one key', () async {
      // Arrange
      await loadPreferences();
      PreferenceBoolean(key: 'flag').value;

      // Act
      Future<bool> write() => PreferenceString(key: 'flag').set('yes');

      // Assert
      await expectLater(write(), throwsA(isA<PreferenceKeyConflictError>()));
    });

    test('a nullable and a plain preference of one type on one key', () async {
      // Arrange
      await loadPreferences();
      PreferenceInt(key: 'count').value;

      // Act
      int? read() => PreferenceIntOrNull(key: 'count').value;

      // Assert
      expect(read, throwsA(isA<PreferenceKeyConflictError>()));
    });

    test('two preferences of the same type and key with different defaults '
        'share what is kept but each reads its own default', () async {
      // Arrange
      await loadPreferences();
      final first = PreferenceInt(key: 'count', defaultValue: 1);
      final second = PreferenceInt(key: 'count', defaultValue: 2);
      final defaults = [first.value, second.value];

      // Act
      await first.set(5);

      // Assert
      expect(defaults, [1, 2]);
      expect(second.value, 5);
    });
  });

  group('enumerations', () {
    test(
      'a value kept outside the declared values reads the default value',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'theme': '"system"'}));

        // Act
        final theme = PreferenceEnumeration(
          key: 'theme',
          defaultValue: _Theme.light,
          values: const [_Theme.light, _Theme.dark],
        );

        // Assert
        expect(theme.value, _Theme.light);
      },
    );

    test(
      'a single value enum set to its value writes and emits nothing more',
      () async {
        // Arrange
        final values = <_Single>[];
        final storage = MemoryPreferencesStorage();
        await loadPreferences(storage);
        final single = PreferenceEnumeration(
          key: 'single',
          defaultValue: _Single.only,
          values: _Single.values,
        );
        final subscription = single.stream.listen(values.add);

        // Act
        await single.set(_Single.only);

        // Assert
        await subscription.cancel();
        expect(values, [_Single.only]);
        expect(storage.values, isEmpty);
      },
    );
  });

  group('notifications', () {
    test('an equal value set twice is emitted once', () async {
      // Arrange
      final values = <String>[];
      await loadPreferences();
      final name = PreferenceString(key: 'name');
      final subscription = name.stream.listen(values.add);
      await name.set('Ada');

      // Act
      await name.set('Ada');

      // Assert
      await subscription.cancel();
      expect(values, ['', 'Ada']);
    });

    test('an equal list set again is neither written nor emitted', () async {
      // Arrange
      final values = <List<String>>[];
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final tags = PreferenceStringList(key: 'tags');
      final subscription = tags.stream.listen(values.add);
      await tags.set(['a', 'b']);

      // Act
      await tags.set(['a', 'b']);

      // Assert
      await subscription.cancel();
      expect(values, hasLength(2));
    });

    test('the same moment in another zone is not emitted again', () async {
      // Arrange
      final values = <DateTime?>[];
      await loadPreferences();
      final at = PreferenceDateTimeOrNull(key: 'at');
      final subscription = at.stream.listen(values.add);
      await at.set(DateTime.utc(2024, 1, 1, 12));

      // Act
      await at.set(DateTime.utc(2024, 1, 1, 12).toLocal());

      // Assert
      await subscription.cancel();
      expect(values, hasLength(2));
    });

    test(
      'a clear emits the default value of each preference that had one',
      () async {
        // Arrange
        final values = <int>[];
        await loadPreferences();
        final count = PreferenceInt(key: 'count', defaultValue: 1);
        await count.set(4);
        final subscription = count.stream.listen(values.add);

        // Act
        await PreferencesStore.current.clear();

        // Assert
        await Future<void>.delayed(Duration.zero);
        await subscription.cancel();
        expect(values, [4, 1]);
      },
    );

    test('the stream ends when the preferences are released', () async {
      // Arrange
      await PreferencesStore.load(
        open: () async => MemoryPreferencesStorage(),
        vault: ValueVault(null),
      );
      final done = PreferenceBoolean(key: 'flag').stream.toList();

      // Act
      await Preferences.dispose();

      // Assert
      expect(await done, [false]);
    });
  });

  group('before the storage is ready', () {
    test('a read throws a typed error', () {
      // Arrange
      final flag = PreferenceBoolean(key: 'flag');

      // Act
      bool read() => flag.value;

      // Assert
      expect(read, throwsA(isA<PreferencesNotInitializedError>()));
    });

    test('a write fails with a typed error', () async {
      // Arrange
      final flag = PreferenceBoolean(key: 'flag');

      // Act
      final write = flag.set(true);

      // Assert
      await expectLater(write, throwsA(isA<PreferencesNotInitializedError>()));
    });

    test('an update fails with a typed error', () async {
      // Arrange
      final count = PreferenceInt(key: 'count');

      // Act
      final write = count.update((value) => value + 1);

      // Assert
      await expectLater(write, throwsA(isA<PreferencesNotInitializedError>()));
    });

    test('a stream sends a typed error and ends', () async {
      // Arrange
      final flag = PreferenceBoolean(key: 'flag');

      final errors = <Object>[];
      final done = Completer<void>();

      // Act
      flag.stream.listen((_) {}, onError: errors.add, onDone: done.complete);
      await done.future;

      // Assert
      expect(errors.single, isA<PreferencesNotInitializedError>());
    });
  });
}
