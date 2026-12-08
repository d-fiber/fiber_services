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

import 'package:fiber_services/src/core/preferences/store/write_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('a write queue', () {
    test('starts a write once the one before it completed', () async {
      // Arrange
      final writes = WriteQueue();
      final first = Completer<bool>();
      final started = <String>[];

      // Act
      final firstDone = writes.run(() {
        started.add('first');
        return first.future;
      });
      final secondDone = writes.run(() async {
        started.add('second');
        return true;
      });
      await Future<void>.delayed(Duration.zero);
      final startedBeforeFirstCompleted = [...started];
      first.complete(true);
      await Future.wait([firstDone, secondDone]);

      // Assert
      expect(startedBeforeFirstCompleted, ['first']);
      expect(started, ['first', 'second']);
    });

    test('runs the next write after one that throws', () async {
      // Arrange
      final writes = WriteQueue();

      // Act
      final failed = writes.run(
        () async => throw StateError('The disk is full.'),
      );
      final next = writes.run(() async => true);

      // Assert
      await expectLater(failed, throwsStateError);
      expect(await next, isTrue);
    });

    test('starts a write at once while none is pending', () {
      // Arrange
      final writes = WriteQueue();
      var hasStarted = false;

      // Act
      unawaited(
        writes.run(() async {
          hasStarted = true;
          return true;
        }),
      );

      // Assert
      expect(hasStarted, isTrue);
    });

    test('runs a write asked for inside a running write after it', () async {
      // Arrange
      final writes = WriteQueue();
      final order = <String>[];
      Future<bool>? inner;

      // Act
      final outer = writes.run(() {
        inner = writes.run(() async {
          order.add('inner');
          return true;
        });
        order.add('outer started');
        return Future<void>.delayed(const Duration(milliseconds: 5)).then((_) {
          order.add('outer done');
          return true;
        });
      });
      await outer;
      await inner;

      // Assert
      expect(order, ['outer started', 'outer done', 'inner']);
    });

    test(
      'runs ten thousand writes in order without growing the stack',
      () async {
        // Arrange
        final writes = WriteQueue();
        final order = <int>[];

        // Act
        final done = [
          for (var i = 0; i < 10000; i++)
            writes.run(() async {
              order.add(i);
              return true;
            }),
        ];
        await Future.wait(done);

        // Assert
        expect(order, [for (var i = 0; i < 10000; i++) i]);
      },
    );
  });
}
