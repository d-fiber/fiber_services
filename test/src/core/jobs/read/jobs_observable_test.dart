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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/jobs/engine/current_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/jobs/jobs_bed.dart';
import '../../../../support/jobs/tasks/scripted_task.dart';

Matcher _isJobsException(JobsErrorCode code) =>
    isA<JobsException>().having((failure) => failure.code, 'code', code);

/// A read of the count of the queued jobs that counts how many times it
/// reads the database.
final class _CountingRead {
  int reads = 0;
  late final JobsObservable<int> observable = JobsObservable<int>.internal(
    read: (store) {
      reads++;
      return store.dao.countInState(JobState.queued);
    },
  );
}

int get _feedListenerCount => CurrentEngine.require().store.feed.listenerCount;

Future<void> _enqueue(String label) =>
    Jobs.enqueue(task: ScriptedTask(label: label));

void main() {
  group('several listeners of one stream', () {
    test('each get the result on listen and each change', () async {
      // Arrange
      await JobsBed.start(paused: true);
      final stream = Jobs.pending.count.stream;
      final first = <int>[];
      final second = <int>[];
      final firstSubscription = stream.listen(first.add);
      final secondSubscription = stream.listen(second.add);
      await pumpEventQueue();

      // Act
      await _enqueue('a');
      await pumpEventQueue();

      // Assert
      expect(first, [0, 1]);
      expect(second, [0, 1]);
      await firstSubscription.cancel();
      await secondSubscription.cancel();
    });

    test('a listener that cancels leaves the other one going', () async {
      // Arrange
      await JobsBed.start(paused: true);
      final stream = Jobs.pending.count.stream;
      final kept = <int>[];
      final cancelled = <int>[];
      final keptSubscription = stream.listen(kept.add);
      final cancelledSubscription = stream.listen(cancelled.add);
      await pumpEventQueue();

      // Act
      await cancelledSubscription.cancel();
      await _enqueue('a');
      await pumpEventQueue();

      // Assert
      expect(kept, [0, 1]);
      expect(cancelled, [0]);
      expect(_feedListenerCount, 1);
      await keptSubscription.cancel();
      expect(_feedListenerCount, 0);
    });

    test('all end with dispose', () async {
      // Arrange
      await JobsBed.start(paused: true);
      final stream = Jobs.pending.count.stream;
      final first = Completer<void>();
      final second = Completer<void>();
      stream
        ..listen(null, onDone: first.complete)
        ..listen(null, onDone: second.complete);
      await pumpEventQueue();

      // Act
      await Jobs.dispose();

      // Assert
      await expectLater(Future.wait([first.future, second.future]), completes);
    });
  });

  group('a burst of writes', () {
    test('is read once, after the last write', () async {
      // Arrange
      await JobsBed.start(paused: true);
      final counting = _CountingRead();
      final counts = <int>[];
      final subscription = counting.observable.stream.listen(counts.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await Future.wait([
        for (var index = 0; index < 50; index++) _enqueue('$index'),
      ]);
      await pumpEventQueue();

      // Assert
      expect(counting.reads, 2);
      expect(counts, [0, 50]);
    });

    test('is read once per listener', () async {
      // Arrange
      await JobsBed.start(paused: true);
      final counting = _CountingRead();
      final first = counting.observable.stream.listen(null);
      final second = counting.observable.stream.listen(null);
      addTearDown(first.cancel);
      addTearDown(second.cancel);
      await pumpEventQueue();

      // Act
      await Future.wait([
        for (var index = 0; index < 50; index++) _enqueue('$index'),
      ]);
      await pumpEventQueue();

      // Assert
      expect(counting.reads, 4);
    });
  });

  group('without the queue', () {
    test('value throws notInitialized before initialize', () {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      final count = Jobs.pending.count;

      // Act
      int read() => count.value;

      // Assert
      expect(read, throwsA(_isJobsException(JobsErrorCode.notInitialized)));
    });

    test('a stream listened to before initialize adds notInitialized and '
        'ends', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();

      // Act
      final stream = Jobs.byId(const JobId(1)).stream;

      // Assert
      await expectLater(
        stream,
        emitsInOrder([
          emitsError(_isJobsException(JobsErrorCode.notInitialized)),
          emitsDone,
        ]),
      );
    });

    test('a stream listened to after dispose adds notInitialized and '
        'ends', () async {
      // Arrange
      await JobsBed.start(paused: true);
      final stream = Jobs.failed.stream;

      // Act
      await Jobs.dispose();

      // Assert
      await expectLater(
        stream,
        emitsInOrder([
          emitsError(_isJobsException(JobsErrorCode.notInitialized)),
          emitsDone,
        ]),
      );
    });
  });

  test('value and stream fail with the same JobsException', () async {
    // Arrange
    await JobsBed.start(paused: true);
    final broken = JobsObservable<int>.internal(
      read: (store) => throw StateError('The disk is gone.'),
    );
    Object? thrown;

    // Act
    try {
      broken.value;
    } on JobsException catch (failure) {
      thrown = failure;
    }

    // Assert
    expect(thrown, _isJobsException(JobsErrorCode.unavailable));
    await expectLater(
      broken.stream,
      emitsError(_isJobsException(JobsErrorCode.unavailable)),
    );
  });
}
