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
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
import 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:fiber_services/src/core/preferences/store/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/preferences/delayed_preferences_storage.dart';
import '../../support/preferences/preferences_support.dart';

enum _Theme { system, light, dark }

void main() {
  group('writes started together', () {
    test('a hundred updates started together count a hundred', () async {
      // Arrange
      await loadPreferences(
        DelayedPreferencesStorage(delay: const Duration(milliseconds: 1)),
      );
      final count = PreferenceInt(key: 'count');

      // Act
      await Future.wait([
        for (var i = 0; i < 100; i++) count.update((value) => value + 1),
      ]);

      // Assert
      expect(count.value, 100);
    });

    test('the last value asked for is the one kept', () async {
      // Arrange
      final storage = DelayedPreferencesStorage(
        delay: const Duration(milliseconds: 5),
      );
      await loadPreferences(storage);
      final flag = PreferenceBoolean(key: 'flag');

      // Act
      await Future.wait([flag.set(true), flag.set(false)]);

      // Assert
      expect(flag.value, isFalse);
      expect(storage.values['flag'], 'false');
    });

    test(
      'two updates that flip a flag together come back to the start',
      () async {
        // Arrange
        await loadPreferences(
          DelayedPreferencesStorage(delay: const Duration(milliseconds: 2)),
        );
        final flag = PreferenceBoolean(key: 'flag');

        // Act
        await Future.wait([
          flag.update((value) => !value),
          flag.update((value) => !value),
        ]);

        // Assert
        expect(flag.value, isFalse);
      },
    );

    test('fifty items added together are all kept', () async {
      // Arrange
      await loadPreferences(
        DelayedPreferencesStorage(delay: const Duration(milliseconds: 1)),
      );
      final pinned = PreferenceStringList(key: 'pinned');

      // Act
      await Future.wait([
        for (var i = 0; i < 50; i++) pinned.update((ids) => [...ids, 'job-$i']),
      ]);

      // Assert
      expect(pinned.value, [for (var i = 0; i < 50; i++) 'job-$i']);
    });

    test(
      'two updates that step through an enum together see each other',
      () async {
        // Arrange
        await loadPreferences(
          DelayedPreferencesStorage(delay: const Duration(milliseconds: 1)),
        );
        final theme = PreferenceEnumeration(
          key: 'theme',
          defaultValue: _Theme.system,
          values: _Theme.values,
        );

        // Act
        await Future.wait([
          theme.update((value) => _Theme.values[value.index + 1]),
          theme.update((value) => _Theme.values[value.index + 1]),
        ]);

        // Assert
        expect(theme.value, _Theme.values[2]);
      },
    );

    test('a reset asked for after a set is kept after it', () async {
      // Arrange
      final storage = DelayedPreferencesStorage(
        delay: const Duration(milliseconds: 2),
      );
      await loadPreferences(storage);
      final name = PreferenceString(key: 'name');

      // Act
      await Future.wait([name.set('Ada'), name.reset()]);

      // Assert
      expect(name.value, '');
      expect(storage.values, isEmpty);
    });

    test('a clear asked for after a set is kept after it', () async {
      // Arrange
      final storage = DelayedPreferencesStorage(
        delay: const Duration(milliseconds: 2),
      );
      await loadPreferences(storage);
      final name = PreferenceString(key: 'name');
      await name.set('Grace');

      // Act
      await Future.wait([name.set('Ada'), PreferencesStore.current.clear()]);

      // Assert
      expect(name.value, '');
      expect(storage.values, isEmpty);
    });

    test(
      'each value of writes started together is emitted once, in order',
      () async {
        // Arrange
        final values = <int>[];
        await loadPreferences(
          DelayedPreferencesStorage(delay: const Duration(milliseconds: 1)),
        );
        final count = PreferenceInt(key: 'count');
        final subscription = count.stream.listen(values.add);

        // Act
        await Future.wait([
          count.set(1),
          count.set(1),
          count.set(2),
          count.set(2),
          count.set(3),
        ]);

        // Assert
        await Future<void>.delayed(Duration.zero);
        await subscription.cancel();
        expect(values, [0, 1, 2, 3]);
      },
    );
  });

  group('a storage that fails', () {
    test(
      'a write it refuses gives false, keeps the value and emits nothing',
      () async {
        // Arrange
        final values = <String>[];
        final storage = DelayedPreferencesStorage()..failWrites = true;
        await loadPreferences(storage);
        final name = PreferenceString(key: 'name');
        final subscription = name.stream.listen(values.add);

        // Act
        final saved = await name.set('Ada');

        // Assert
        await subscription.cancel();
        expect(saved, isFalse);
        expect(name.value, '');
        expect(values, ['']);
      },
    );

    test('a write after a refused one is still kept', () async {
      // Arrange
      final storage = DelayedPreferencesStorage()..failWrites = true;
      await loadPreferences(storage);
      final name = PreferenceString(key: 'name');
      final refused = await name.set('Ada');
      storage.failWrites = false;

      // Act
      final saved = await name.set('Grace');

      // Assert
      expect(refused, isFalse);
      expect(saved, isTrue);
      expect(name.value, 'Grace');
    });

    test('an update whose change throws gives its error and lets the next '
        'writes run', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');

      // Act
      final failed = count.update((value) => throw StateError('No count.'));
      final next = count.update((value) => value + 1);

      // Assert
      await expectLater(failed, throwsStateError);
      expect(await next, isTrue);
      expect(count.value, 1);
    });

    test(
      'a load whose reads fail throws, and a later load tries again',
      () async {
        // Arrange
        final storage = DelayedPreferencesStorage()..failReads = true;
        final failed = PreferencesStore.load(
          open: () async => storage,
          vault: ValueVault(null),
        );
        await expectLater(failed, throwsStateError);
        storage.failReads = false;

        // Act
        await loadPreferences(storage);

        // Assert
        expect(Preferences.isInitialized.value, isTrue);
      },
    );
  });

  group('the lifecycle of the store', () {
    test(
      'two loads together load once, the storage of the second unread',
      () async {
        // Arrange
        final first = MemoryPreferencesStorage({'name': '"first"'});
        final second = MemoryPreferencesStorage({'name': '"second"'});

        // Act
        await Future.wait([
          PreferencesStore.load(
            open: () async => first,
            vault: ValueVault(null),
          ),
          PreferencesStore.load(
            open: () async => second,
            vault: ValueVault(null),
          ),
        ]);
        addTearDown(PreferencesStore.unload);

        // Assert
        expect(PreferenceString(key: 'name').value, 'first');
      },
    );

    test('a release keeps the write the storage already started, and '
        'refuses the one waiting behind it', () async {
      // Arrange
      final storage = DelayedPreferencesStorage(
        delay: const Duration(milliseconds: 5),
      );
      await PreferencesStore.load(
        open: () async => storage,
        vault: ValueVault(null),
      );
      final name = PreferenceString(key: 'name');
      final running = name.set('Ada');
      final waiting = name.set('Grace');

      // Act
      await Preferences.dispose();

      // Assert
      expect(await running, isTrue);
      expect(await waiting, isFalse);
      expect(storage.values['name'], '"Ada"');
    });

    test('isInitialized follows one load and one release', () async {
      // Arrange
      final seen = <bool>[];
      final subscription = Preferences.isInitialized.stream.listen(seen.add);
      await Preferences.initialize(storage: MemoryPreferencesStorage());
      final whileLoaded = Preferences.isInitialized.value;

      // Act
      await Preferences.dispose();
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      // Assert
      expect(whileLoaded, isTrue);
      expect(Preferences.isInitialized.value, isFalse);
      expect(seen, [false, true, false]);
    });

    test('isInitialized stays false when the load fails', () async {
      // Arrange
      final seen = <bool>[];
      final subscription = Preferences.isInitialized.stream.listen(seen.add);

      // Act
      await expectLater(
        PreferencesStore.load(
          open: () async => throw StateError('no storage'),
          vault: ValueVault(null),
        ),
        throwsStateError,
      );
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      // Assert
      expect(Preferences.isInitialized.value, isFalse);
      expect(seen, [false]);
    });

    test('a release twice in a row releases once', () async {
      // Arrange
      await PreferencesStore.load(
        open: () async => MemoryPreferencesStorage(),
        vault: ValueVault(null),
      );

      // Act
      await Future.wait([Preferences.dispose(), Preferences.dispose()]);

      // Assert
      expect(Preferences.isInitialized.value, isFalse);
    });

    test('a release while the load runs waits for it, then releases', () async {
      // Arrange
      final load = PreferencesStore.load(
        open: () async {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return MemoryPreferencesStorage();
        },
        vault: ValueVault(null),
      );

      // Act
      await Preferences.dispose();

      // Assert
      await load;
      expect(Preferences.isInitialized.value, isFalse);
    });

    test('the keys kept list the keys of an older version too', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'legacy': '1'}));

      // Act
      final keys = PreferencesStore.current.keys;

      // Assert
      expect(keys, {'legacy'});
    });
  });

  group('zones', () {
    test('a write made in a zone whose microtasks run later, as in the fake '
        'time of a widget test, completes there and never keeps the release '
        'waiting', () async {
      // Arrange
      await PreferencesStore.load(
        open: () async => MemoryPreferencesStorage(),
        vault: ValueVault(null),
      );
      final queued = <void Function()>[];
      final fakeTime = Zone.current.fork(
        specification: ZoneSpecification(
          scheduleMicrotask: (self, parent, zone, task) => queued.add(task),
        ),
      );
      final flag = PreferenceBoolean(key: 'flag');
      var saved = false;
      fakeTime.run(
        () => unawaited(flag.set(true).then((value) => saved = value)),
      );
      while (queued.isNotEmpty) {
        queued.removeAt(0)();
      }

      // Act
      final release = Preferences.dispose().timeout(const Duration(seconds: 2));

      // Assert
      await expectLater(release, completes);
      expect(saved, isTrue);
    });
  });

  group('the database of the database package', () {
    test('a value outside ASCII is kept in its table and read back', () async {
      // Arrange
      final database = sqlite3.openInMemory();
      await Preferences.initialize(database: database);
      addTearDown(Preferences.dispose);
      final city = PreferenceString(key: 'ville_東京');

      // Act
      await city.set('Zürich');

      // Assert
      final rows = database.select(
        'SELECT value FROM preferences_values WHERE key = ?',
        ['ville_東京'],
      );
      expect(rows.single['value'], '"Zürich"');
      expect(city.value, 'Zürich');
    });
  });

  group('performance', () {
    test('ten thousand writes complete within a generous budget', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      final watch = Stopwatch()..start();

      // Act
      for (var i = 0; i < 10000; i++) {
        await count.update((value) => value + 1);
      }

      // Assert
      watch.stop();
      expect(count.value, 10000);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      printOnFailure('10k writes: ${watch.elapsedMilliseconds} ms');
    });

    test('ten thousand writes started together complete within a generous '
        'budget', () async {
      // Arrange
      await loadPreferences();
      final count = PreferenceInt(key: 'count');
      final watch = Stopwatch()..start();

      // Act
      await Future.wait([
        for (var i = 0; i < 10000; i++) count.update((value) => value + 1),
      ]);

      // Assert
      watch.stop();
      expect(count.value, 10000);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test(
      'a hundred thousand reads complete within a generous budget',
      () async {
        // Arrange
        await loadPreferences(MemoryPreferencesStorage({'name': '"Ada"'}));
        final name = PreferenceString(key: 'name');
        final watch = Stopwatch()..start();

        // Act
        var length = 0;
        for (var i = 0; i < 100000; i++) {
          length += name.value.length;
        }

        // Assert
        watch.stop();
        expect(length, 300000);
        expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      },
    );
  });
}
