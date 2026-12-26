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

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/events/definition/event_name.dart';
import 'package:fiber_services/src/events/event_stream.dart';
import 'package:fiber_services/src/service/errors/service_setup_error.dart';
import 'package:fiber_services/src/service/scope/service_scope.dart';
import 'package:fiber_services/src/service/service_impl.dart';
import 'package:flutter_test/flutter_test.dart';

abstract interface class _Clock {}

final class _FakeClock extends ServiceImpl implements _Clock {}

final class _SetupFailure implements Exception {
  const _SetupFailure();
}

void main() {
  late ServiceScope scope;
  setUp(() => scope = ServiceScope());

  test('a slot gives back the service it was set with', () {
    // Arrange
    final slot = scope.slot<_Clock>();
    final clock = _FakeClock();

    // Act
    slot.set(clock);

    // Assert
    expect(slot.service, same(clock));
    expect(slot.isFilled, isTrue);
  });

  test('reading an empty slot throws', () {
    // Arrange
    final slot = scope.slot<_Clock>();

    // Act
    _Clock read() => slot.service;

    // Assert
    expect(read, throwsA(isA<NotInitializedError>()));
  });

  test('setting a filled slot throws', () {
    // Arrange
    final slot = scope.slot<_Clock>()..set(_FakeClock());

    // Act
    void setAgain() => slot.set(_FakeClock());

    // Assert
    expect(setAgain, throwsA(isA<ServiceAlreadyRegisteredError>()));
  });

  test('a service read before the services start is a NotInitializedError', () {
    // Arrange
    final slot = scope.slot<_Clock>();

    // Act
    _Clock read() => slot.service;

    // Assert
    expect(read, throwsA(isA<NotInitializedError>()));
  });

  test('a lazy service is created once, on its first read', () {
    // Arrange
    var creations = 0;
    final slot = scope.slot<_Clock>()
      ..setLazy(
        create: () {
          creations++;
          return _FakeClock();
        },
      );

    // Act
    final first = slot.service;
    final second = slot.service;

    // Assert
    expect(second, same(first));
    expect(creations, 1);
  });

  test('a lazy service that needs itself throws instead of looping', () {
    // Arrange
    late final ServiceSlot<_Clock> slot;
    slot = scope.slot<_Clock>()..setLazy(create: () => slot.service as _FakeClock);

    // Act
    _Clock read() => slot.service;

    // Assert
    expect(read, throwsA(isA<ServiceCycleError>()));
  });

  test('reset empties every slot, without calling anything on the '
      'services', () async {
    // Arrange
    final lazy = scope.slot<_Clock>()..setLazy(create: _FakeClock.new);
    final ready = scope.slot<_FakeClock>()..set(_FakeClock());
    final neverRead = scope.slot<Object>()..setLazy(create: _FakeClock.new);
    lazy.service;

    // Act
    await scope.reset();

    // Assert
    expect(lazy.isFilled, isFalse);
    expect(ready.isFilled, isFalse);
    expect(neverRead.isFilled, isFalse);
  });

  test('a slot can be filled again after a reset', () async {
    // Arrange
    final slot = scope.slot<_Clock>()..set(_FakeClock());
    await scope.reset();
    final clock = _FakeClock();

    // Act
    slot.set(clock);

    // Assert
    expect(slot.service, same(clock));
  });

  test('a failed initialize empties the slots it filled', () async {
    // Arrange
    final slot = scope.slot<_Clock>();

    // Act
    final start = scope.initialize(() async {
      slot.set(_FakeClock());
      throw const _SetupFailure();
    });

    // Assert
    await expectLater(start, throwsA(isA<_SetupFailure>()));
    expect(slot.isFilled, isFalse);
  });

  group('isInitialized', () {
    test('is false before initialize', () {
      // Act
      final isInitialized = scope.isInitialized.value;

      // Assert
      expect(isInitialized, isFalse);
    });

    test('emits false, true, then false over one initialize and reset', () async {
      // Arrange
      final slot = scope.slot<_Clock>();
      final values = <bool>[];
      final subscription = scope.isInitialized.stream.listen(values.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await scope.initialize(() async => slot.set(_FakeClock()));
      await pumpEventQueue();
      await scope.reset();
      await pumpEventQueue();

      // Assert
      expect(values, [false, true, false]);
    });

    test('stays false when initialize fails', () async {
      // Arrange
      final values = <bool>[];
      final subscription = scope.isInitialized.stream.listen(values.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      try {
        await scope.initialize(() async => throw const _SetupFailure());
      } on _SetupFailure {
        await pumpEventQueue();
      }

      // Assert
      expect(scope.isInitialized.value, isFalse);
      expect(values, [false]);
    });

    test('stays false when a service is put in its slot by hand', () {
      // Arrange
      final slot = scope.slot<_Clock>();

      // Act
      slot.set(_FakeClock());

      // Assert
      expect(scope.isInitialized.value, isFalse);
    });
  });

  test('an event sent while the services start reaches a service that listens later', () async {
    // Arrange
    const paid = EventStream<String>.internal(EventName('paid'));
    final heard = <String>[];

    // Act
    await scope.initialize(() async {
      paid.sendInternal('o1');
      paid.listen(heard.add);
    });

    // Assert
    expect(heard, ['o1']);
  });

  test('reset closes the listens of the events', () async {
    // Arrange
    const paid = EventStream<String>.internal(EventName('paid'));
    final heard = <String>[];
    await scope.initialize(() async => paid.listen(heard.add));

    // Act
    await scope.reset();
    paid.sendInternal('o1');

    // Assert
    expect(heard, isEmpty);
  });
}
