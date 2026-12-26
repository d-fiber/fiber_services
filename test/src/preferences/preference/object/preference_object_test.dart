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

import 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/preferences/preference/object/preference_object.dart';
import 'package:fiber_services/src/preferences/preference/object/preference_object_or_null.dart';
import 'package:fiber_services/src/preferences/storage/memory_preferences_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/preferences/object_preferences.dart';
import '../../../../support/preferences/preferences_support.dart';

final class _Filters {
  static const _Filters none = _Filters(status: 'all', radius: 10);
  final String status;
  final int radius;

  const _Filters({required this.status, required this.radius});

  factory _Filters.fromJson(Map<String, Object?> json) =>
      _Filters(status: json['status']! as String, radius: json['radius']! as int);

  Map<String, Object?> toJson() => {'status': status, 'radius': radius};
}

final class _Unregistered {
  const _Unregistered();

  Map<String, Object?> toJson() => const {};
}

PreferenceObject<_Filters> _filters() => objectPreference(
  key: 'job_filters',
  defaultValue: _Filters.none,
  toJson: (filters) => filters.toJson(),
  fromJson: (json) => _Filters.fromJson(json as Map<String, Object?>),
);

void main() {
  group('PreferenceObject', () {
    test('keeps the JSON of its value and reads it back', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final filters = _filters();

      // Act
      await filters.set(const _Filters(status: 'open', radius: 25));

      // Assert
      expect(storage.values, {'job_filters': '{"status":"open","radius":25}'});
      expect(filters.value.status, 'open');
      expect(filters.value.radius, 25);
    });

    test('a value of the same JSON is the same value', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      final filters = _filters();

      // Act
      final isSaved = await filters.set(const _Filters(status: 'all', radius: 10));

      // Assert
      expect(isSaved, isTrue);
      expect(storage.values, isEmpty);
    });

    test('reads its default value when the JSON no longer decodes', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'job_filters': '{"status":3}'}));
      final filters = _filters();

      // Act
      final value = filters.value;

      // Assert
      expect(value, same(_Filters.none));
    });

    test('nullable reads null until a value is kept', () async {
      // Arrange
      await loadPreferences();
      final filters = objectPreferenceOrNull(
        key: 'saved_filters',
        toJson: (filters) => filters.toJson(),
        fromJson: (json) => _Filters.fromJson(json as Map<String, Object?>),
      );

      // Act
      final before = filters.value;
      await filters.set(_Filters.none);

      // Assert
      expect(before, isNull);
      expect(filters.value?.status, 'all');
    });

    test('a model whose codec is not registered throws on read, with its key and type', () async {
      // Arrange
      await loadPreferences(MemoryPreferencesStorage({'unregistered': '{}'}));
      final unregistered = PreferenceObject<_Unregistered>(key: 'unregistered', defaultValue: const _Unregistered());

      // Act
      Object? read() => unregistered.value;

      // Assert
      expect(
        read,
        throwsA(
          isA<PreferenceCodecMissingError>()
              .having((error) => error.key, 'key', 'unregistered')
              .having((error) => error.type, 'type', _Unregistered)
              .having((error) => error.message, 'message', contains('FiberServices.initialize()')),
        ),
      );
    });

    test('a model whose codec is not registered throws on write too', () async {
      // Arrange
      await loadPreferences();
      final unregistered = PreferenceObjectOrNull<_Unregistered>(key: 'unregistered');

      // Act
      Future<bool> write() => unregistered.set(const _Unregistered());

      // Assert
      await expectLater(write, throwsA(isA<PreferenceCodecMissingError>()));
    });

    test('a plain declaration reads through the codec registered for its model', () async {
      // Arrange
      final storage = MemoryPreferencesStorage();
      await loadPreferences(storage);
      _filters();
      final declared = PreferenceObject<_Filters>(key: 'declared_filters', defaultValue: _Filters.none);

      // Act
      await declared.set(const _Filters(status: 'done', radius: 3));

      // Assert
      expect(storage.values, {'declared_filters': '{"status":"done","radius":3}'});
      expect(declared.value.status, 'done');
    });
  });
}
