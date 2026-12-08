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

import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration_or_null.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/storage/preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Size { small, medium, large }

/// A node that can hold itself, to build a cycle.
final class _Node {
  final List<Object?> children = [];
}

/// Releases the preferences and loads them again from [storage].
Future<void> _restart(PreferencesStorage storage) async {
  await Preferences.dispose();
  await Preferences.initialize(storage: storage);
}

void main() {
  setUp(() => Preferences.initialize(storage: MemoryPreferencesStorage()));
  tearDown(Preferences.dispose);

  group('doubles', () {
    test(
      'NaN and the infinities of an unbounded double survive a restart',
      () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await _restart(storage);
        final nan = PreferenceDouble(key: 'nan');
        final positive = PreferenceDouble(key: 'positive');
        final negative = PreferenceDoubleOrNull(key: 'negative');

        // Act
        await nan.set(double.nan);
        await positive.set(double.infinity);
        await negative.set(double.negativeInfinity);
        await _restart(storage);

        // Assert
        expect(nan.value.isNaN, isTrue);
        expect(positive.value, double.infinity);
        expect(negative.value, double.negativeInfinity);
      },
    );

    test('the infinities set on a bounded double read as its bounds', () async {
      // Arrange
      final ratio = PreferenceDouble(key: 'ratio', min: -1, max: 1);

      // Act
      await ratio.set(double.infinity);
      final high = ratio.value;
      await ratio.set(double.negativeInfinity);
      final low = ratio.value;

      // Assert
      expect(high, 1);
      expect(low, -1);
    });

    test('min equal to max always reads that one value', () async {
      // Arrange
      final fixed = PreferenceDouble(
        key: 'fixed',
        defaultValue: 2.5,
        min: 2.5,
        max: 2.5,
      );

      // Act
      final saved = await fixed.set(100);

      // Assert
      expect(saved, isTrue);
      expect(fixed.value, 2.5);
      expect(fixed.isStored, isFalse);
    });

    test('a min greater than max by the smallest step is refused', () {
      // Arrange
      const max = 1.0;
      const min = 1.0000000000000002;

      // Act
      PreferenceDouble build() =>
          PreferenceDouble(key: 'ratio', defaultValue: 1, min: min, max: max);

      // Assert
      expect(build, throwsA(isA<PreferenceInvalidBoundsError>()));
    });

    test('a NaN default value of a bounded double is refused', () {
      // Arrange
      PreferenceDouble build() =>
          PreferenceDouble(key: 'ratio', defaultValue: double.nan, max: 1);

      // Act
      final building = build;

      // Assert
      expect(building, throwsA(isA<PreferenceInvalidBoundsError>()));
    });

    test('infinite bounds are accepted and keep every finite value', () async {
      // Arrange
      final ratio = PreferenceDouble(
        key: 'ratio',
        min: double.negativeInfinity,
        max: double.infinity,
      );

      // Act
      await ratio.set(-double.maxFinite);

      // Assert
      expect(ratio.value, -double.maxFinite);
    });

    test('texts kept out of the bounds declared since read as the nearest '
        'bound', () async {
      // Arrange
      await _restart(
        MemoryPreferencesStorage({
          'high': '"Infinity"',
          'low': '-1e308',
          'nan': '"NaN"',
        }),
      );

      // Act
      final high = PreferenceDouble(key: 'high', max: 10).value;
      final low = PreferenceDouble(key: 'low', min: 0).value;
      final nan = PreferenceDouble(key: 'nan', defaultValue: 3, min: 0).value;

      // Assert
      expect(high, 10);
      expect(low, 0);
      expect(nan, 3);
    });

    test(
      'the smallest and the largest doubles survive a restart exactly',
      () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await _restart(storage);
        final tiny = PreferenceDouble(key: 'tiny');
        final huge = PreferenceDouble(key: 'huge');
        final third = PreferenceDouble(key: 'third');

        // Act
        await tiny.set(double.minPositive);
        await huge.set(double.maxFinite);
        await third.set(1 / 3);
        await _restart(storage);

        // Assert
        expect(tiny.value, double.minPositive);
        expect(huge.value, double.maxFinite);
        expect(third.value, 1 / 3);
      },
    );

    test('a JSON number too large for a double reads as an infinity, then '
        'its bound', () async {
      // Arrange
      await _restart(MemoryPreferencesStorage({'ratio': '1e400'}));

      // Act
      final ratio = PreferenceDouble(key: 'ratio', max: 5).value;

      // Assert
      expect(ratio, 5);
    });
  });

  group('ints', () {
    test('the extremes of a 64-bit int survive a restart exactly', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await _restart(storage);
      final largest = PreferenceInt(key: 'largest');
      final smallest = PreferenceIntOrNull(key: 'smallest');
      final unsafe = PreferenceInt(key: 'unsafe');

      // Act
      await largest.set(9223372036854775807);
      await smallest.set(-9223372036854775808);
      await unsafe.set((1 << 53) + 1);
      await _restart(storage);

      // Assert
      expect(largest.value, 9223372036854775807);
      expect(smallest.value, -9223372036854775808);
      expect(unsafe.value, (1 << 53) + 1);
    });

    test('an int kept beyond 64 bits reads the default value', () async {
      // Arrange
      await _restart(
        MemoryPreferencesStorage({'count': '99999999999999999999999'}),
      );

      // Act
      final count = PreferenceInt(key: 'count', defaultValue: 7).value;

      // Assert
      expect(count, 7);
    });

    test('an update past the largest int wraps to the smallest one, which '
        'a max cannot catch', () async {
      // Arrange
      final bounded = PreferenceInt(key: 'bounded', max: 9223372036854775807);
      await bounded.set(9223372036854775807);

      // Act
      await bounded.update((value) => value + 1);

      // Assert
      expect(bounded.value, -9223372036854775808);
    });

    test('a min equal to max always reads that value', () async {
      // Arrange
      final fixed = PreferenceInt(
        key: 'fixed',
        defaultValue: 3,
        min: 3,
        max: 3,
      );

      // Act
      await fixed.update((value) => value + 10);

      // Assert
      expect(fixed.value, 3);
      expect(fixed.isStored, isFalse);
    });

    test('a number kept with a fraction reads the default value', () async {
      // Arrange
      await _restart(MemoryPreferencesStorage({'count': '2.5', 'one': '1.0'}));

      // Act
      final count = PreferenceInt(key: 'count', defaultValue: 9).value;
      final one = PreferenceInt(key: 'one', defaultValue: 9).value;

      // Assert
      expect(count, 9);
      expect(one, 9);
    });
  });

  group('texts', () {
    for (final text in <String, String>{
      'empty': '',
      'a NUL': 'a\u0000b',
      'emoji and a joiner': '👩‍👩‍👧 🇫🇷',
      'right to left': 'مرحبا ${String.fromCharCode(0x202E)}abc',
      'an unpaired high surrogate': 'cut \uD83D',
      'an unpaired low surrogate': '\uDE00 tail',
      'JSON in the text': '{"a":[1,2]}',
      'the encrypted prefix': 'encrypted:v1:AAAA',
      'quotes and backslashes': r'"\"\\u0000',
      'control characters': '\t\n\r\b\f\u001F',
    }.entries) {
      test('${text.key} survives a restart as it was', () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await _restart(storage);
        final name = PreferenceString(key: 'name', defaultValue: 'default');

        // Act
        await name.set(text.value);
        await _restart(storage);

        // Assert
        expect(name.value, text.value);
        expect(name.isStored, isTrue);
      });
    }

    test('a text of ten megabytes survives a restart whole', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await _restart(storage);
      final blob = PreferenceStringOrNull(key: 'blob');
      final text = 'é' * (10 * 1024 * 1024);

      // Act
      final saved = await blob.set(text);
      await _restart(storage);

      // Assert
      expect(saved, isTrue);
      expect(blob.value?.length, text.length);
      expect(blob.value, text);
    });

    test(
      'a JSON text of a number kept for a text reads the default value',
      () async {
        // Arrange
        await _restart(MemoryPreferencesStorage({'name': '42'}));

        // Act
        final name = PreferenceString(key: 'name', defaultValue: 'none').value;

        // Assert
        expect(name, 'none');
      },
    );
  });

  group('lists of texts', () {
    test('a hundred thousand items with duplicates keep their order', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await _restart(storage);
      final ids = PreferenceStringList(key: 'ids');
      final items = [for (var i = 0; i < 100000; i++) 'id_${i % 100}'];

      // Act
      await ids.set(items);
      await _restart(storage);

      // Assert
      expect(ids.value, items);
    });

    test('empty texts and duplicates are items like the others', () async {
      // Arrange
      final ids = PreferenceStringListOrNull(key: 'ids');

      // Act
      await ids.set(['', '', 'a', '']);

      // Assert
      expect(ids.value, ['', '', 'a', '']);
      expect(ids.hasValue, isTrue);
    });

    test(
      'an empty list of a nullable preference is a value, not null',
      () async {
        // Arrange
        final ids = PreferenceStringListOrNull(key: 'ids');

        // Act
        await ids.set(const []);

        // Assert
        expect(ids.value, isEmpty);
        expect(ids.isNull, isFalse);
      },
    );

    test('a list kept with a null item reads the default value', () async {
      // Arrange
      await _restart(MemoryPreferencesStorage({'ids': '["a",null]'}));

      // Act
      final ids = PreferenceStringList(key: 'ids', defaultValue: ['x']).value;

      // Assert
      expect(ids, ['x']);
    });

    test(
      'the default list given cannot be changed through the preference',
      () async {
        // Arrange
        final given = ['a'];
        final ids = PreferenceStringList(key: 'ids', defaultValue: given);

        // Act
        given.add('b');

        // Assert
        expect(ids.value, ['a']);
        expect(() => ids.value.add('c'), throwsUnsupportedError);
      },
    );
  });

  group('dates', () {
    for (final date in <String, DateTime>{
      'the year 0': DateTime.utc(0),
      'the last moment of 9999': DateTime.utc(
        9999,
        12,
        31,
        23,
        59,
        59,
        999,
        999,
      ),
      'the first moment Dart holds': DateTime.fromMicrosecondsSinceEpoch(
        -8640000000000000000,
        isUtc: true,
      ),
      'the last moment Dart holds': DateTime.fromMicrosecondsSinceEpoch(
        8640000000000000000,
        isUtc: true,
      ),
      'a moment with microseconds': DateTime.utc(2024, 2, 29, 1, 2, 3, 4, 5),
      'a year before 0': DateTime.utc(-1, 6),
    }.entries) {
      test('${date.key} survives a restart exactly', () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await _restart(storage);
        final moment = PreferenceDateTimeOrNull(key: 'moment');

        // Act
        await moment.set(date.value);
        await _restart(storage);

        // Assert
        expect(moment.value, date.value);
      });
    }

    test('a local moment is read back as the same instant in UTC', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await _restart(storage);
      final moment = PreferenceDateTime(
        key: 'moment',
        defaultValue: DateTime.utc(2000),
      );
      final local = DateTime(2031, 7, 14, 23, 30, 0, 1, 2);

      // Act
      await moment.set(local);
      await _restart(storage);

      // Assert
      expect(moment.value.isUtc, isTrue);
      expect(moment.value.microsecondsSinceEpoch, local.microsecondsSinceEpoch);
    });

    test('a date kept without a zone reads as local time, in UTC', () async {
      // Arrange
      await _restart(
        MemoryPreferencesStorage({'moment': '"2031-07-14T10:00:00"'}),
      );

      // Act
      final moment = PreferenceDateTimeOrNull(key: 'moment').value;

      // Assert
      expect(moment, DateTime(2031, 7, 14, 10).toUtc());
      expect(moment?.isUtc, isTrue);
    });
  });

  group('durations', () {
    for (final duration in <String, Duration>{
      'a negative duration': const Duration(days: -3, microseconds: -1),
      'a duration of zero': Duration.zero,
      'the largest duration': const Duration(microseconds: 9223372036854775807),
      'the smallest duration': const Duration(
        microseconds: -9223372036854775808,
      ),
    }.entries) {
      test('${duration.key} survives a restart exactly', () async {
        // Arrange
        final storage = MemoryPreferencesStorage();
        await _restart(storage);
        final lock = PreferenceDurationOrNull(key: 'lock');

        // Act
        await lock.set(duration.value);
        await _restart(storage);

        // Assert
        expect(lock.value, duration.value);
      });
    }

    test('a duration kept as a fraction reads the default value', () async {
      // Arrange
      await _restart(MemoryPreferencesStorage({'lock': '1.5'}));

      // Act
      final lock = PreferenceDuration(
        key: 'lock',
        defaultValue: const Duration(seconds: 9),
      ).value;

      // Assert
      expect(lock, const Duration(seconds: 9));
    });
  });

  group('enumerations', () {
    test('a value moved in the list of values keeps its name', () async {
      // Arrange
      await _restart(MemoryPreferencesStorage({'size': '"large"'}));

      // Act
      final size = PreferenceEnumeration(
        key: 'size',
        defaultValue: _Size.small,
        values: _Size.values.reversed.toList(),
      ).value;

      // Assert
      expect(size, _Size.large);
    });

    test(
      'a name of an older build, renamed since, reads the default value',
      () async {
        // Arrange
        await _restart(MemoryPreferencesStorage({'size': '"huge"'}));

        // Act
        final size = PreferenceEnumeration(
          key: 'size',
          defaultValue: _Size.medium,
          values: _Size.values,
        ).value;

        // Assert
        expect(size, _Size.medium);
      },
    );

    test('an index kept by an older build reads the default value', () async {
      // Arrange
      await _restart(MemoryPreferencesStorage({'size': '2'}));

      // Act
      final size = PreferenceEnumerationOrNull(
        key: 'size',
        values: _Size.values,
      ).value;

      // Assert
      expect(size, isNull);
    });

    test('a value left out of the values set reads the default value and '
        'keeps nothing', () async {
      // Arrange
      final size = PreferenceEnumeration(
        key: 'size',
        defaultValue: _Size.small,
        values: const [_Size.small, _Size.medium],
      );

      // Act
      await size.set(_Size.large);

      // Assert
      expect(size.value, _Size.small);
      expect(size.isStored, isFalse);
    });

    test('a value left out of the values set on a nullable preference reads '
        'null and keeps nothing', () async {
      // Arrange
      final size = PreferenceEnumerationOrNull(
        key: 'size',
        values: const [_Size.small],
      );
      await size.set(_Size.small);

      // Act
      await size.set(_Size.large);

      // Assert
      expect(size.value, isNull);
      expect(size.isStored, isFalse);
    });
  });

  group('objects', () {
    test(
      'a fromJson that throws reads the default value, also for null',
      () async {
        // Arrange
        await _restart(MemoryPreferencesStorage({'a': '{}', 'b': '{}'}));

        // Act
        final plain = PreferenceObject<String>(
          key: 'a',
          defaultValue: 'none',
          toJson: (value) => value,
          fromJson: (json) => throw const FormatException('old shape'),
        ).value;
        final nullable = PreferenceObjectOrNull<String>(
          key: 'b',
          toJson: (value) => value,
          fromJson: (json) => throw StateError('old shape'),
        ).value;

        // Assert
        expect(plain, 'none');
        expect(nullable, isNull);
      },
    );

    test('a toJson giving a cycle is refused with a typed error', () async {
      // Arrange
      final node = _Node();
      node.children.add(node.children);
      final tree = PreferenceObjectOrNull<_Node>(
        key: 'tree',
        toJson: (value) => value.children,
        fromJson: (json) => _Node(),
      );

      // Act
      final write = tree.set(node);

      // Assert
      await expectLater(write, throwsA(isA<PreferenceNotEncodableError>()));
      expect(tree.isStored, isFalse);
    });

    for (final unsupported in <String, Object>{
      'a NaN inside a map': {'ratio': double.nan},
      'a map with int keys': {1: 'one'},
      'a DateTime inside a list': [DateTime.utc(2000)],
      'a set': {'a'},
    }.entries) {
      test('a toJson giving ${unsupported.key} is refused with a typed '
          'error', () async {
        // Arrange
        final value = PreferenceObjectOrNull<Object>(
          key: 'value',
          toJson: (value) => value,
          fromJson: (json) => json,
        );

        // Act
        final write = value.set(unsupported.value);

        // Assert
        await expectLater(write, throwsA(isA<PreferenceNotEncodableError>()));
      });
    }

    test(
      'a toJson that throws fails the set and lets the next writes run',
      () async {
        // Arrange
        final value = PreferenceObjectOrNull<int>(
          key: 'value',
          toJson: (value) => value < 0 ? throw StateError('negative') : value,
          fromJson: (json) => json as int,
        );

        // Act
        final failing = value.set(-1);
        final next = value.set(2);

        // Assert
        await expectLater(failing, throwsStateError);
        expect(await next, isTrue);
        expect(value.value, 2);
      },
    );

    test('a map its owner changes after set is kept as it was given', () async {
      // Arrange
      final settings = <String, Object?>{'volume': 1};
      final value = PreferenceObjectOrNull<Map<String, Object?>>(
        key: 'settings',
        toJson: (value) => value,
        fromJson: (json) =>
            Map<String, Object?>.of(json as Map<String, Object?>),
      );

      // Act
      await value.set(settings);
      settings['volume'] = 2;

      // Assert
      expect(value.value, {'volume': 1});
    });
  });

  group('booleans', () {
    for (final kept in ['"true"', '1', '0', '[]', '{}']) {
      test('$kept kept for a boolean reads the default value', () async {
        // Arrange
        await _restart(MemoryPreferencesStorage({'flag': kept}));

        // Act
        final flag = PreferenceBoolean(key: 'flag', defaultValue: true).value;

        // Assert
        expect(flag, isTrue);
      });
    }
  });

  group('keys', () {
    for (final blank in ['', ' ', '\t\n', ' ', '　', ' ']) {
      test('${blank.codeUnits} is refused as a key', () {
        // Arrange
        PreferenceBoolean build() => PreferenceBoolean(key: blank);

        // Act
        final building = build;

        // Assert
        expect(building, throwsA(isA<PreferenceInvalidKeyError>()));
      });
    }

    test(
      'a key with spaces around it is another key than the trimmed one',
      () async {
        // Arrange
        final spaced = PreferenceInt(key: ' count ');
        final trimmed = PreferenceInt(key: 'count');

        // Act
        await spaced.set(1);

        // Assert
        expect(trimmed.value, 0);
        expect(Preferences.store.keys, {' count '});
      },
    );

    test('keys that differ only by their case are two keys', () async {
      // Arrange
      final lower = PreferenceInt(key: 'theme');
      final upper = PreferenceString(key: 'THEME');

      // Act
      await lower.set(1);
      await upper.set('dark');

      // Assert
      expect(lower.value, 1);
      expect(upper.value, 'dark');
    });

    test('a key that looks like a JSON or a cipher text is a key like any '
        'other', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await _restart(storage);
      final json = PreferenceInt(key: '{"a":1}');
      final cipher = PreferenceInt(key: 'encrypted:v1:');

      // Act
      await json.set(1);
      await cipher.set(2);
      await _restart(storage);

      // Assert
      expect(json.value, 1);
      expect(cipher.value, 2);
    });

    test('a key declared twice with different defaults reads each default '
        'and shares the value kept', () async {
      // Arrange
      final first = PreferenceString(key: 'name', defaultValue: 'first');
      final second = PreferenceString(key: 'name', defaultValue: 'second');

      // Act
      final before = [first.value, second.value];
      await second.set('kept');

      // Assert
      expect(before, ['first', 'second']);
      expect([first.value, second.value], ['kept', 'kept']);
    });

    test(
      'a key declared with two bounds clamps each read in its own bounds',
      () async {
        // Arrange
        final narrow = PreferenceInt(key: 'level', max: 5);
        final wide = PreferenceInt(key: 'level', max: 50);

        // Act
        await wide.set(20);

        // Assert
        expect(narrow.value, 5);
        expect(wide.value, 20);
      },
    );

    test('a text and a nullable text on one key are refused at the second '
        'read, and the first keeps working', () async {
      // Arrange
      final text = PreferenceString(key: 'name');
      final nullable = PreferenceStringOrNull(key: 'name');
      await text.set('kept');

      // Act
      String? read() => nullable.value;

      // Assert
      expect(read, throwsA(isA<PreferenceKeyConflictError>()));
      expect(text.value, 'kept');
    });
  });
}
