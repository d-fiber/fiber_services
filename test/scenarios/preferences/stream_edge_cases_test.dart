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

import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_object.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/preferences/preferences_support.dart';

/// A value without an `==` of its own, so that two equal values are two
/// different objects.
final class _Point {
  final int x;

  const _Point(this.x);

  factory _Point.fromJson(Object json) =>
      _Point((json as Map<String, Object?>)['x']! as int);

  Map<String, Object?> toJson() => {'x': x};
}

void main() {
  group('listeners', () {
    test(
      'one added while a value is emitted gets the value now first',
      () async {
        // Arrange
        await loadPreferences();
        final count = PreferenceInt(key: 'count');
        final late = <int>[];
        StreamSubscription<int>? added;
        final first = count.stream.listen((value) {
          if (value == 1) added ??= count.stream.listen(late.add);
        });
        addTearDown(first.cancel);
        addTearDown(() => added?.cancel());

        // Act
        await count.set(1);
        await pumpEventQueue();
        await count.set(2);
        await pumpEventQueue();

        // Assert
        expect(late, [1, 2]);
      },
    );

    test(
      'one that cancels another while a value is emitted stops it',
      () async {
        // Arrange
        await loadPreferences();
        final count = PreferenceInt(key: 'count');
        final second = <int>[];
        late StreamSubscription<int> other;
        final first = count.stream.listen((value) {
          if (value == 1) unawaited(other.cancel());
        });
        other = count.stream.listen(second.add);
        addTearDown(first.cancel);

        // Act
        await count.set(1);
        await pumpEventQueue();
        await count.set(2);
        await pumpEventQueue();

        // Assert
        expect(second, isNot(contains(2)));
      },
    );

    test(
      'one that throws leaves the others and the writes as they were',
      () async {
        // Arrange
        await loadPreferences();
        final count = PreferenceInt(key: 'count');
        final errors = <Object>[];
        final others = <int>[];
        await runZonedGuarded(() async {
          final thrower = count.stream.listen((value) {
            if (value > 0) throw StateError('listener broke');
          });
          final other = count.stream.listen(others.add);

          // Act
          await count.set(1);
          await count.set(2);
          await pumpEventQueue();
          await thrower.cancel();
          await other.cancel();
        }, (error, _) => errors.add(error));

        // Assert
        expect(errors, hasLength(2));
        expect(others, [0, 1, 2]);
        expect(count.value, 2);
      },
    );

    test('a thousand listeners each get every value', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      final seen = List<List<int>>.generate(1000, (_) => []);
      final subscriptions = [
        for (final values in seen) count.stream.listen(values.add),
      ];
      addTearDown(
        () => Future.wait([for (final s in subscriptions) s.cancel()]),
      );

      // Act
      await count.set(1);
      await count.set(2);
      await pumpEventQueue();

      // Assert
      expect(seen, everyElement([0, 1, 2]));
    });

    test('ten thousand listens and cancels leave a write as fast and '
        'emitted once', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      for (var i = 0; i < 10000; i++) {
        await count.stream.listen((_) {}).cancel();
      }
      final emitted = <int>[];
      final subscription = count.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      await count.set(1);
      await pumpEventQueue();

      // Assert
      expect(emitted, [0, 1]);
    });

    test('a paused listener gets the values it missed once resumed', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      final emitted = <int>[];
      final subscription = count.stream.listen(emitted.add)..pause();
      addTearDown(subscription.cancel);

      // Act
      await count.set(1);
      await count.set(2);
      subscription.resume();
      await pumpEventQueue();

      // Assert
      expect(emitted, [0, 1, 2]);
    });

    test('a listener that sets the value it is given loops no more', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      final emitted = <int>[];
      final subscription = count.stream.listen((value) {
        emitted.add(value);
        unawaited(count.set(value));
      });
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await count.set(3);
      await pumpEventQueue();

      // Assert
      expect(emitted, [0, 3]);
    });
  });

  group('equal values', () {
    test('the same moment in UTC and in local time is emitted once', () async {
      // Arrange
      await loadPreferences();
      final moment = PreferenceDateTime(
        key: 'moment',
        defaultValue: DateTime.utc(2000),
      );
      final emitted = <DateTime>[];
      final subscription = moment.stream.listen(emitted.add);
      addTearDown(subscription.cancel);
      final instant = DateTime.utc(2030, 1, 2, 3, 4, 5, 6, 7);

      // Act
      await moment.set(instant);
      await moment.set(instant.toLocal());
      await pumpEventQueue();

      // Assert
      expect(emitted, [DateTime.utc(2000), instant]);
      expect(moment.value.isUtc, isTrue);
    });

    test('NaN set again is neither written nor emitted', () async {
      // Arrange
      final storage = await loadPreferences();
      final ratio = PreferenceDouble(key: 'ratio');
      await ratio.set(double.nan);
      final emitted = <double>[];
      final subscription = ratio.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      final saved = await ratio.set(double.nan);
      await pumpEventQueue();

      // Assert
      expect(saved, isTrue);
      expect(emitted, hasLength(1));
      expect(emitted.single.isNaN, isTrue);
      expect((storage as MemoryPreferencesStorage).values['ratio'], '"NaN"');
    });

    test('-0.0 is not 0.0, so it is written and emitted', () async {
      // Arrange
      final storage = await loadPreferences();
      final ratio = PreferenceDouble(key: 'ratio');
      final emitted = <double>[];
      final subscription = ratio.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      await ratio.set(-0.0); // ignore: prefer_int_literals
      await ratio.set(-0.0); // ignore: prefer_int_literals
      await pumpEventQueue();

      // Assert
      expect(emitted, hasLength(2));
      expect(emitted.last.isNegative, isTrue);
      expect(ratio.value.isNegative, isTrue);
      expect((storage as MemoryPreferencesStorage).values, {'ratio': '-0.0'});
    });

    test('a list of the same items in a new list is emitted once', () async {
      // Arrange
      await loadPreferences();
      final tags = PreferenceStringList(key: 'tags');
      final emitted = <List<String>>[];
      final subscription = tags.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      await tags.set(['a', 'b']);
      await tags.set(['a', 'b']);
      await tags.update((value) => [...value]);
      await pumpEventQueue();

      // Assert
      expect(emitted, [
        <String>[],
        ['a', 'b'],
      ]);
    });

    test('an object without == of the same JSON is emitted once', () async {
      // Arrange
      await loadPreferences();
      final point = PreferenceObject(
        key: 'point',
        defaultValue: const _Point(0),
        toJson: (point) => point.toJson(),
        fromJson: _Point.fromJson,
      );
      final emitted = <int>[];
      final subscription = point.stream.listen((value) => emitted.add(value.x));
      addTearDown(subscription.cancel);

      // Act
      await point.set(const _Point(4));
      await point.set(_Point.fromJson(const {'x': 4}));
      await point.set(const _Point(0));
      await pumpEventQueue();

      // Assert
      expect(emitted, [0, 4, 0]);
    });

    test(
      'a reset to a default equal to the value kept emits nothing',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'tags': '["a"]'}));
        final tags = PreferenceStringList(key: 'tags', defaultValue: ['a']);
        final emitted = <List<String>>[];
        final subscription = tags.stream.listen(emitted.add);
        addTearDown(subscription.cancel);

        // Act
        await tags.reset();
        await pumpEventQueue();

        // Assert
        expect(emitted, [
          ['a'],
        ]);
        expect(tags.isStored, isFalse);
      },
    );
  });

  group('the stream of a nullable preference', () {
    test('goes from a value to null and back', () async {
      // Arrange
      await loadPreferences();
      final url = PreferenceStringOrNull(key: 'url');
      final emitted = <String?>[];
      final subscription = url.stream.listen(emitted.add);
      addTearDown(subscription.cancel);

      // Act
      await url.set('/a');
      await url.set(null);
      await url.set('/b');
      await url.reset();
      await url.set('');
      await pumpEventQueue();

      // Assert
      expect(emitted, [null, '/a', null, '/b', null, '']);
    });

    test('of two preferences on one key, each gets its own default value '
        'after a reset', () async {
      // Arrange
      await loadPreferences();
      final small = PreferenceInt(key: 'size', defaultValue: 1);
      final large = PreferenceInt(key: 'size', defaultValue: 100);
      final smalls = <int>[];
      final larges = <int>[];
      final subscriptions = [
        small.stream.listen(smalls.add),
        large.stream.listen(larges.add),
      ];
      addTearDown(
        () => Future.wait([for (final s in subscriptions) s.cancel()]),
      );

      // Act
      await small.set(50);
      await large.reset();
      await pumpEventQueue();

      // Assert
      expect(smalls, [1, 50, 1]);
      expect(larges, [100, 50, 100]);
    });
  });

  group('the stream across the lifecycle', () {
    test('ends on release, and a new listen after the next load follows '
        'the new storage', () async {
      // Arrange
      await Preferences.initialize(
        storage: MemoryPreferencesStorage({'name': '"first"'}),
      );
      final name = PreferenceString(key: 'name');
      final before = <String>[];
      final ended = Completer<void>();
      name.stream.listen(before.add, onDone: ended.complete);
      await pumpEventQueue();

      // Act
      await Preferences.dispose();
      await ended.future;
      await Preferences.initialize(
        storage: MemoryPreferencesStorage({'name': '"second"'}),
      );
      addTearDown(Preferences.dispose);
      final after = await name.stream.first;

      // Assert
      expect(before, ['first']);
      expect(after, 'second');
    });

    test('a listen of a preference whose key another type took sends the '
        'conflict and ends', () async {
      // Arrange
      await loadPreferences();
      PreferenceString(key: 'shared').value;
      final other = PreferenceStringOrNull(key: 'shared');

      // Act
      final events = other.stream.toList();

      // Assert
      await expectLater(events, throwsA(isA<PreferenceKeyConflictError>()));
    });
  });

  group('listeners of other keys', () {
    test('a write wakes the listeners of its own key only', () async {
      // Arrange
      await loadPreferences();
      final a = PreferenceInt(key: 'a');
      final b = PreferenceInt(key: 'b');
      final seenByB = <int>[];
      final subscription = b.stream.listen(seenByB.add);
      addTearDown(subscription.cancel);

      // Act
      await a.set(1);
      await a.reset();
      await pumpEventQueue();

      // Assert
      expect(seenByB, [0]);
    });

    test('a key followed again after every listener left gets the next '
        'values', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      await count.stream.listen((_) {}).cancel();
      final emitted = <int>[];

      // Act
      final subscription = count.stream.listen(emitted.add);
      addTearDown(subscription.cancel);
      await count.set(1);
      await pumpEventQueue();

      // Assert
      expect(emitted, [0, 1]);
    });

    test(
      'a clear wakes every key followed, each with its default value',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'a': '1', 'b': '2'}));
        final a = PreferenceInt(key: 'a');
        final b = PreferenceInt(key: 'b', defaultValue: 9);
        final seen = <int>[];
        final subscriptions = [
          a.stream.listen(seen.add),
          b.stream.listen(seen.add),
        ];
        addTearDown(
          () => Future.wait([for (final s in subscriptions) s.cancel()]),
        );
        await pumpEventQueue();

        // Act
        await Preferences.store.clear();
        await pumpEventQueue();

        // Assert
        expect(seen, [1, 2, 0, 9]);
      },
    );

    test('an object whose JSON holds objects with a toJson is neither '
        'written nor emitted again for the same JSON', () async {
      // Arrange
      final storage = await loadPreferences() as MemoryPreferencesStorage;
      final points = PreferenceObject<List<_Point>>(
        key: 'points',
        defaultValue: const [],
        toJson: (points) => {'points': points},
        fromJson: (json) => [
          for (final point
              in (json as Map<String, Object?>)['points']! as List<Object?>)
            _Point.fromJson(point!),
        ],
      );
      final emitted = <int>[];
      final subscription = points.stream.listen(
        (value) => emitted.add(value.length),
      );
      addTearDown(subscription.cancel);
      await points.set(const [_Point(1)]);
      final stored = storage.values['points'];

      // Act
      final saved = await points.set(const [_Point(1)]);
      await pumpEventQueue();

      // Assert
      expect(saved, isTrue);
      expect(stored, '{"points":[{"x":1}]}');
      expect(emitted, [0, 1]);
    });
  });

  group('performance', () {
    test('two thousand writes while twenty thousand other preferences are '
        'followed complete within a generous budget', () async {
      // Arrange
      await loadPreferences();
      final others = [
        for (var i = 0; i < 20000; i++)
          PreferenceInt(key: 'other_$i').stream.listen((_) {}),
      ];
      addTearDown(() => Future.wait([for (final s in others) s.cancel()]));
      final count = PreferenceInt(key: 'count');
      final watch = Stopwatch()..start();

      // Act
      for (var i = 1; i <= 2000; i++) {
        await count.set(i);
      }

      // Assert
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('a hundred writes of a list of ten thousand texts followed by a '
        'listener complete within a generous budget', () async {
      // Arrange
      await loadPreferences();
      final ids = PreferenceStringList(key: 'ids');
      final subscription = ids.stream.listen((_) {});
      addTearDown(subscription.cancel);
      final items = [for (var i = 0; i < 10000; i++) 'id_$i'];
      final watch = Stopwatch()..start();

      // Act
      for (var i = 0; i < 100; i++) {
        await ids.set([...items, '$i']);
      }

      // Assert
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });
}
