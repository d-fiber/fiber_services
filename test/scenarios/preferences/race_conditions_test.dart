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
import 'dart:io';
import 'dart:isolate';

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
import 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
import 'package:fiber_services/src/core/preferences/preferences.dart';
import 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../support/preferences/delayed_preferences_storage.dart';
import '../../support/preferences/preferences_support.dart';

/// The database file at [path], in WAL mode as the database of the app is,
/// waiting for the lock of another isolate rather than failing.
CommonDatabase _openFile(String path) => sqlite3.open(path)
  ..execute('PRAGMA busy_timeout = 5000')
  ..execute('PRAGMA journal_mode = WAL');

/// Writes [value] under [key] in the database file at [path], from an
/// isolate of its own, as a second engine of the app would.
Future<void> _writeFromIsolate({
  required String path,
  required String key,
  required int value,
}) => Isolate.run(() async {
  await Preferences.initialize(
    database: _openFile(path),
    keys: MemoryKeyStore(),
  );
  await PreferenceInt(key: key).set(value);
  await Preferences.dispose();
});

void main() {
  group('writes racing each other', () {
    test('sets, updates and resets interleaved end on the last one asked '
        'for, in memory and in the storage', () async {
      // Arrange
      final storage = await loadPreferences(
        DelayedPreferencesStorage(delay: const Duration(microseconds: 50)),
      );
      final count = PreferenceInt(key: 'count');
      final writes = <Future<bool>>[];

      // Act
      for (var i = 0; i < 300; i++) {
        writes.add(switch (i % 3) {
          0 => count.update((value) => value + 2),
          1 => count.set(i),
          _ => count.reset(),
        });
      }
      writes.add(count.update((value) => value + 7));
      final results = await Future.wait(writes);

      // Assert
      expect(results, everyElement(isTrue));
      expect(count.value, 7);
      expect((storage as DelayedPreferencesStorage).values['count'], '7');
    });

    test('a thousand updates of ten preferences started together all '
        'count', () async {
      // Arrange
      await loadPreferences(DelayedPreferencesStorage());
      final counts = [
        for (var i = 0; i < 10; i++) PreferenceInt(key: 'count_$i'),
      ];

      // Act
      await Future.wait([
        for (var i = 0; i < 1000; i++)
          counts[i % 10].update((value) => value + 1),
      ]);

      // Assert
      expect([for (final count in counts) count.value], List.filled(10, 100));
    });

    test('an update whose change throws in the middle of others leaves '
        'them all counted', () async {
      // Arrange
      await loadPreferences(
        DelayedPreferencesStorage(delay: const Duration(microseconds: 10)),
      );
      final count = PreferenceInt(key: 'count');

      // Act
      final writes = [
        for (var i = 0; i < 50; i++)
          count.update((value) {
            if (i == 25) throw StateError('change failed');
            return value + 1;
          }),
      ];
      final results = await Future.wait([
        for (final write in writes)
          write.then<bool?>((saved) => saved, onError: (Object _) => null),
      ]);

      // Assert
      expect(results.where((saved) => saved == null), hasLength(1));
      expect(count.value, 49);
    });

    test('an update reads the value a slow write before it kept', () async {
      // Arrange
      await loadPreferences(
        DelayedPreferencesStorage(delay: const Duration(milliseconds: 20)),
      );
      final name = PreferenceString(key: 'name');
      final seen = <String>[];

      // Act
      final first = name.set('slow');
      final second = name.update((value) {
        seen.add(value);
        return '$value then fast';
      });
      await Future.wait([first, second]);

      // Assert
      expect(seen, ['slow']);
      expect(name.value, 'slow then fast');
    });

    test('a set asked for inside an update runs after it', () async {
      // Arrange
      await loadPreferences(DelayedPreferencesStorage());
      final count = PreferenceInt(key: 'count');
      Future<bool>? inner;

      // Act
      await count.update((value) {
        inner = count.set(100);
        return value + 1;
      });
      final afterUpdate = count.value;
      await inner;

      // Assert
      expect(afterUpdate, 1);
      expect(count.value, 100);
    });

    test('an update started by a listener of the stream counts on the '
        'value it was given', () async {
      // Arrange
      await loadPreferences(DelayedPreferencesStorage());
      final count = PreferenceInt(key: 'count');
      final emitted = <int>[];
      final done = Completer<void>();
      final subscription = count.stream.listen((value) {
        emitted.add(value);
        if (value < 5) {
          unawaited(count.update((current) => current + 1));
        } else if (!done.isCompleted) {
          done.complete();
        }
      });
      addTearDown(subscription.cancel);

      // Act
      await done.future.timeout(const Duration(seconds: 5));

      // Assert
      expect(emitted, [0, 1, 2, 3, 4, 5]);
      expect(count.value, 5);
    });

    test(
      'a list changed by its owner after set is kept as it was given',
      () async {
        // Arrange
        await loadPreferences(
          DelayedPreferencesStorage(delay: const Duration(milliseconds: 10)),
        );
        final ids = PreferenceStringList(key: 'ids');
        final given = ['a'];

        // Act
        final slow = ids.set(const ['first']);
        final queued = ids.set(given);
        given.add('added after set');
        await Future.wait([slow, queued]);

        // Assert
        expect(ids.value, ['a']);
      },
    );
  });

  group('writes around the lifecycle', () {
    test(
      'a write before the end of the load fails with a typed error',
      () async {
        // Arrange
        final loading = Preferences.initialize(
          storage: MemoryPreferencesStorage(),
        );
        addTearDown(Preferences.dispose);

        // Act
        final write = PreferenceInt(key: 'count').set(1);

        // Assert
        await expectLater(
          write,
          throwsA(isA<PreferencesNotInitializedError>()),
        );
        await loading;
      },
    );

    test('a write after the release fails with a typed error and keeps '
        'nothing', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await Preferences.initialize(storage: storage);
      final count = PreferenceInt(key: 'count');
      await Preferences.dispose();

      // Act
      final write = count.set(1);

      // Assert
      await expectLater(write, throwsA(isA<PreferencesNotInitializedError>()));
      expect(storage.values, isEmpty);
    });

    test('an update waiting behind a slow write when the preferences are '
        'released returns false', () async {
      // Arrange
      final storage = DelayedPreferencesStorage(
        delay: const Duration(milliseconds: 20),
      );
      await Preferences.initialize(storage: storage);
      final count = PreferenceInt(key: 'count');

      // Act
      final slow = count.set(1);
      final waiting = count.update((value) => value + 1);
      await Preferences.dispose();

      // Assert
      expect(await slow, isTrue);
      expect(await waiting, isFalse);
      expect(storage.values, {'count': '1'});
    });

    test('a load asked for right after a release, without waiting for it, '
        'ends loaded', () async {
      // Arrange
      await Preferences.initialize(storage: MemoryPreferencesStorage());
      final second = MemoryPreferencesStorage({'count': '2'});

      // Act
      final release = Preferences.dispose();
      final load = Preferences.initialize(storage: second);
      await Future.wait([release, load]);
      addTearDown(Preferences.dispose);

      // Assert
      expect(Preferences.isInitialized.value, isTrue);
      expect(PreferenceInt(key: 'count').value, 2);
    });

    test('a load asked for while a release closes the storage reads the new '
        'storage', () async {
      // Arrange
      await Preferences.initialize(
        storage: MemoryPreferencesStorage({'count': '1'}),
      );
      final count = PreferenceInt(key: 'count');

      // Act
      final release = Preferences.dispose();
      await Future<void>.delayed(Duration.zero);
      final load = Preferences.initialize(
        storage: MemoryPreferencesStorage({'count': '2'}),
      );
      await Future.wait([release, load]);
      addTearDown(Preferences.dispose);

      // Assert
      expect(Preferences.isInitialized.value, isTrue);
      expect(count.value, 2);
    });

    test('a release asked for twice, then a load, ends loaded', () async {
      // Arrange
      await Preferences.initialize(storage: MemoryPreferencesStorage());

      // Act
      final first = Preferences.dispose();
      final second = Preferences.dispose();
      final load = Preferences.initialize(
        storage: MemoryPreferencesStorage({'count': '3'}),
      );
      await Future.wait([first, second, load]);
      addTearDown(Preferences.dispose);

      // Assert
      expect(Preferences.isInitialized.value, isTrue);
      expect(PreferenceInt(key: 'count').value, 3);
    });

    test('a load, a release and a load asked for together end on the '
        'second storage', () async {
      // Arrange
      final first = MemoryPreferencesStorage({'count': '1'});
      final second = MemoryPreferencesStorage({'count': '2'});

      // Act
      final loads = [
        Preferences.initialize(storage: first),
        Preferences.dispose(),
        Preferences.initialize(storage: second),
      ];
      await Future.wait(loads);
      addTearDown(Preferences.dispose);

      // Assert
      expect(Preferences.isInitialized.value, isTrue);
      expect(PreferenceInt(key: 'count').value, 2);
    });

    test('a hundred loads and releases in a row end released', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();

      // Act
      final steps = [
        for (var i = 0; i < 100; i++)
          if (i.isEven)
            Preferences.initialize(storage: storage)
          else
            Preferences.dispose(),
      ];
      await Future.wait(steps);

      // Assert
      expect(Preferences.isInitialized.value, isFalse);
    });

    test('a write the storage already started when released is kept for '
        'the next load', () async {
      // Arrange
      final storage = DelayedPreferencesStorage(
        delay: const Duration(milliseconds: 10),
      );
      await Preferences.initialize(storage: storage);
      final name = PreferenceStringOrNull(key: 'name');

      // Act
      final write = name.set('kept');
      await Preferences.dispose();
      await write;
      await Preferences.initialize(storage: storage);
      addTearDown(Preferences.dispose);

      // Assert
      expect(name.value, 'kept');
    });
  });

  group('several isolates on one database file', () {
    late String path;

    setUp(() {
      final folder = Directory.systemTemp.createTempSync('preferences_');
      addTearDown(() => folder.deleteSync(recursive: true));
      path = '${folder.path}/app.db';
    });

    test(
      'a value written by another isolate is read at the next load',
      () async {
        // Arrange
        await _writeFromIsolate(path: path, key: 'count', value: 41);

        // Act
        await Preferences.initialize(
          database: _openFile(path),
          keys: MemoryKeyStore(),
        );
        addTearDown(Preferences.dispose);

        // Assert
        expect(PreferenceInt(key: 'count').value, 41);
      },
    );

    test('a value written by another isolate after the load is not seen '
        'before the next one, and the last write wins', () async {
      // Arrange
      await Preferences.initialize(
        database: _openFile(path),
        keys: MemoryKeyStore(),
      );
      final count = PreferenceInt(key: 'count');
      await count.set(1);

      // Act
      await _writeFromIsolate(path: path, key: 'count', value: 2);
      final seen = count.value;
      await count.set(3);
      await Preferences.dispose();
      await Preferences.initialize(
        database: _openFile(path),
        keys: MemoryKeyStore(),
      );
      addTearDown(Preferences.dispose);

      // Assert
      expect(seen, 1);
      expect(count.value, 3);
    });

    test('isolates writing together keep every key', () async {
      // Arrange
      await _writeFromIsolate(path: path, key: 'warm_up', value: 0);

      // Act
      await Future.wait([
        for (var i = 0; i < 4; i++)
          _writeFromIsolate(path: path, key: 'key_$i', value: i),
      ]);
      await Preferences.initialize(
        database: _openFile(path),
        keys: MemoryKeyStore(),
      );
      addTearDown(Preferences.dispose);

      // Assert
      expect(
        [for (var i = 0; i < 4; i++) PreferenceInt(key: 'key_$i').value],
        [0, 1, 2, 3],
      );
    });
  });
}
