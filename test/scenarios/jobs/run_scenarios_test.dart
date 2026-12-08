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
import 'dart:typed_data';

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';
import '../../support/jobs/tasks/typed_task.dart';

void main() {
  test('a job that answers done ends done after one attempt', () async {
    // Arrange
    final bed = await JobsBed.start();

    // Act
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    final job = Jobs.byId(id).value!;
    expect(Scripts.started, ['a']);
    expect(job.state, JobState.done);
    expect(job.attempts, 1);
    expect(job.finishedAt, bed.clock.now());
    expect(job.error, isNull);
    expect(job.name, const JobName('scripted'));
    expect(Jobs.attempts(id).value.single.result, JobAttemptResult.done);
  });

  test('the context of an attempt gives the id and the attempt', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async => const JobOutcome.retry(Duration.zero),
    );

    // Act
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        retry: RetryPolicy.exponential(attempts: 2),
      ),
    );
    await Jobs.idle;
    await Jobs.idle;

    // Assert
    expect(Scripts.contexts.map((context) => context.id), [id, id]);
    expect(Scripts.contexts.map((context) => context.attempt), [1, 2]);
  });

  test('a job that answers fail ends failed with its reason', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async => const JobOutcome.fail('Refused.'),
    );

    // Act
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    final job = Jobs.byId(id).value!;
    expect(job.state, JobState.failed);
    expect(job.attempts, 1);
    expect(
      job.error,
      const JobError(kind: JobErrorKind.failed, message: 'Refused.'),
    );
    expect(Jobs.failed.value.single.id, id);
  });

  test(
    'a job that throws is tried again after the wait of its policy',
    () async {
      // Arrange
      final bed = await JobsBed.start();
      Scripts.on(
        label: 'a',
        script: (context) async => throw const FormatException('Bad.'),
      );

      // Act
      final id = await Jobs.enqueue(
        task: const ScriptedTask(
          label: 'a',
          retry: RetryPolicy.exponential(
            first: Duration(seconds: 10),
            attempts: 3,
          ),
        ),
      );
      await Jobs.idle;

      // Assert
      final job = Jobs.byId(id).value!;
      expect(job.state, JobState.queued);
      expect(job.attempts, 1);
      expect(job.error?.kind, JobErrorKind.thrown);
      expect(job.error?.type, 'FormatException');
      expect(job.error?.message, 'FormatException: Bad.');
      final wait = job.nextRunAt.difference(bed.clock.now());
      expect(wait, greaterThanOrEqualTo(const Duration(seconds: 8)));
      expect(wait, lessThanOrEqualTo(const Duration(seconds: 10)));
    },
  );

  test(
    'the waits double after each failed attempt, with their jitter',
    () async {
      // Arrange
      final bed = await JobsBed.start();
      Scripts.on(
        label: 'a',
        script: (context) async => throw StateError('Down.'),
      );
      final waits = <Duration>[];
      final id = await Jobs.enqueue(
        task: const ScriptedTask(
          label: 'a',
          retry: RetryPolicy.exponential(
            first: Duration(seconds: 1),
            max: Duration(seconds: 6),
            attempts: 6,
          ),
        ),
      );
      await Jobs.idle;

      // Act
      for (var attempt = 1; attempt < 6; attempt++) {
        final job = Jobs.byId(id).value!;
        final wait = job.nextRunAt.difference(bed.clock.now());
        waits.add(wait);
        await bed.advance(wait);
      }

      // Assert
      final bases = [1, 2, 4, 6, 6];
      for (var index = 0; index < waits.length; index++) {
        final base = Duration(seconds: bases[index]);
        expect(waits[index], lessThanOrEqualTo(base), reason: 'wait $index');
        expect(
          waits[index],
          greaterThanOrEqualTo(base * (1 - RetryPolicy.jitter)),
          reason: 'wait $index',
        );
      }
      expect(Jobs.byId(id).value?.state, JobState.failed);
      expect(Jobs.attempts(id).value, hasLength(6));
    },
  );

  test('a job does not run again before its wait is over', () async {
    // Arrange
    final bed = await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async => throw StateError('Down.'),
    );
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        retry: RetryPolicy.exponential(first: Duration(seconds: 10)),
      ),
    );
    await Jobs.idle;

    // Act
    await bed.advance(const Duration(seconds: 7));

    // Assert
    expect(Jobs.byId(id).value?.attempts, 1);
    expect(Scripts.started, ['a']);
  });

  test('retry(after) runs the job again after exactly that wait', () async {
    // Arrange
    final bed = await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async {
        return context.attempt == 1
            ? const JobOutcome.retry(Duration(seconds: 42))
            : const JobOutcome.done();
      },
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;
    final waiting = Jobs.byId(id).value!;

    // Act
    await bed.advance(const Duration(seconds: 41));
    final early = Jobs.byId(id).value!.attempts;
    await bed.advance(const Duration(seconds: 1));

    // Assert
    expect(waiting.nextRunAt.difference(waiting.updatedAt).inSeconds, 42);
    expect(waiting.error, const JobError(kind: JobErrorKind.retried));
    expect(early, 1);
    expect(Jobs.byId(id).value?.state, JobState.done);
    expect(Jobs.byId(id).value?.error, isNull);
  });

  test('retry() without a wait takes the wait of the policy', () async {
    // Arrange
    final bed = await JobsBed.start();
    Scripts.on(label: 'a', script: (context) async => const JobOutcome.retry());

    // Act
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        retry: RetryPolicy.exponential(first: Duration(minutes: 1)),
      ),
    );
    await Jobs.idle;

    // Assert
    final wait = Jobs.byId(id).value!.nextRunAt.difference(bed.clock.now());
    expect(wait, lessThanOrEqualTo(const Duration(minutes: 1)));
    expect(wait, greaterThanOrEqualTo(const Duration(seconds: 48)));
  });

  test(
    'a job that always asks to retry fails once its attempts are used',
    () async {
      // Arrange
      final bed = await JobsBed.start();
      Scripts.on(
        label: 'a',
        script: (context) async => const JobOutcome.retry(Duration.zero),
      );

      // Act
      final id = await Jobs.enqueue(
        task: const ScriptedTask(
          label: 'a',
          retry: RetryPolicy.exponential(attempts: 3),
        ),
      );
      for (var round = 0; round < 5; round++) {
        await bed.advance(Duration.zero);
      }

      // Assert
      final job = Jobs.byId(id).value!;
      expect(job.state, JobState.failed);
      expect(job.attempts, 3);
      expect(job.error?.kind, JobErrorKind.retried);
      expect(Scripts.started, hasLength(3));
    },
  );

  test('a job with RetryPolicy.none fails at its first error', () async {
    // Arrange
    await JobsBed.start();
    Scripts.on(
      label: 'a',
      script: (context) async => throw StateError('Down.'),
    );

    // Act
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', retry: RetryPolicy.none()),
    );
    await Jobs.idle;

    // Assert
    expect(Jobs.byId(id).value?.state, JobState.failed);
    expect(Jobs.byId(id).value?.maxAttempts, 1);
  });

  test(
    'the options give their retry policy to a job enqueued without one',
    () async {
      // Arrange
      await JobsBed.start(
        options: const JobsOptions(
          retry: RetryPolicy.exponential(attempts: 4),
          timeout: null,
        ),
      );

      // Act
      final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));

      // Assert
      expect(Jobs.byId(id).value?.maxAttempts, 4);
    },
  );

  test('a task keeps every type of field through the database', () async {
    // Arrange
    await JobsBed.start();
    final task = TypedTask(
      count: -3,
      ratio: 2.5,
      flag: true,
      text: 'café',
      at: DateTime.utc(2026, 3, 4, 5, 6, 7, 8, 9),
      wait: const Duration(minutes: 3, microseconds: 7),
      bytes: Uint8List.fromList([0, 1, 254, 255]),
      shade: Shade.green,
      photo: const PhotoId(42),
      slug: Slug.of('a-b'),
      point: const Point(x: 3, y: -4),
      maybeAt: DateTime.utc(2027),
      maybeShade: Shade.red,
      maybePhoto: const PhotoId(7),
      maybeBytes: Uint8List(0),
      maybePoint: const Point(x: 0, y: 0),
    );

    // Act
    await Jobs.enqueue(task: task);
    await Jobs.idle;

    // Assert
    final received = Scripts.received.single as TypedTask;
    expect(received.count, -3);
    expect(received.ratio, 2.5);
    expect(received.flag, isTrue);
    expect(received.text, 'café');
    expect(received.at, DateTime.utc(2026, 3, 4, 5, 6, 7, 8, 9));
    expect(received.wait, const Duration(minutes: 3, microseconds: 7));
    expect(received.bytes, [0, 1, 254, 255]);
    expect(received.shade, Shade.green);
    expect(received.photo, const PhotoId(42));
    expect(received.slug, Slug.of('a-b'));
    expect(received.point, const Point(x: 3, y: -4));
    expect(received.maybeCount, isNull);
    expect(received.maybeAt, DateTime.utc(2027));
    expect(received.maybeShade, Shade.red);
    expect(received.maybePhoto, const PhotoId(7));
    expect(received.maybeBytes, isEmpty);
    expect(received.maybePoint, const Point(x: 0, y: 0));
  });

  test('a double with no fraction comes back as a double', () async {
    // Arrange
    await JobsBed.start();
    final task = TypedTask(
      count: 0,
      ratio: 2,
      flag: false,
      text: '',
      at: DateTime.utc(2026),
      wait: Duration.zero,
      bytes: Uint8List(0),
      shade: Shade.red,
      photo: const PhotoId(0),
      slug: Slug.of(''),
      point: const Point(x: 0, y: 0),
    );

    // Act
    await Jobs.enqueue(task: task);
    await Jobs.idle;

    // Assert
    expect((Scripts.received.single as TypedTask).ratio, 2.0);
  });

  test('a local time comes back as the same moment in UTC', () async {
    // Arrange
    await JobsBed.start();
    final local = DateTime(2026, 6, 1, 12);
    final task = TypedTask(
      count: 0,
      ratio: 0,
      flag: false,
      text: '',
      at: local,
      wait: Duration.zero,
      bytes: Uint8List(0),
      shade: Shade.red,
      photo: const PhotoId(0),
      slug: Slug.of(''),
      point: const Point(x: 0, y: 0),
    );

    // Act
    await Jobs.enqueue(task: task);
    await Jobs.idle;

    // Assert
    final at = (Scripts.received.single as TypedTask).at;
    expect(at.isUtc, isTrue);
    expect(at.isAtSameMomentAs(local), isTrue);
  });

  test('enqueue refuses a task outside the registry', () async {
    // Arrange
    await JobsBed.start();

    // Act
    final enqueue = Jobs.enqueue(task: const UnregisteredTask());

    // Assert
    await expectLater(
      enqueue,
      throwsA(
        isA<JobsException>().having(
          (failure) => failure.code,
          'code',
          JobsErrorCode.unknownJob,
        ),
      ),
    );
  });

  test('enqueue refuses a retry policy it cannot follow', () async {
    // Arrange
    await JobsBed.start();
    const policies = [
      RetryPolicy.exponential(attempts: 0),
      RetryPolicy.exponential(first: Duration.zero),
      RetryPolicy.exponential(
        first: Duration(minutes: 2),
        max: Duration(minutes: 1),
      ),
    ];

    // Act
    final codes = <JobsErrorCode>[];
    for (final policy in policies) {
      try {
        await Jobs.enqueue(
          task: ScriptedTask(label: 'a', retry: policy),
        );
      } on JobsException catch (failure) {
        codes.add(failure.code);
      }
    }

    // Assert
    expect(codes, List.filled(3, JobsErrorCode.invalidOptions));
    expect(Jobs.pending.count.value, 0);
  });

  test('progress shows on the running job and is cleared after', () async {
    // Arrange
    await JobsBed.start();
    final gate = Completer<void>();
    Scripts.on(
      label: 'a',
      script: (context) async {
        context
          ..progress(0.25)
          ..progress(1.5);
        await gate.future;
        context.progress(0.75);
        return const JobOutcome.done();
      },
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();

    // Act
    final during = Jobs.byId(id).value!;
    final running = Jobs.running.value;
    gate.complete();
    await Jobs.idle;

    // Assert
    expect(during.state, JobState.running);
    expect(during.progress, 1.0);
    expect(running.single.id, id);
    expect(Jobs.byId(id).value?.progress, isNull);
  });

  test('a progress after the attempt ended is ignored', () async {
    // Arrange
    await JobsBed.start();
    late JobContext kept;
    Scripts.on(
      label: 'a',
      script: (context) async {
        kept = context;
        return const JobOutcome.done();
      },
    );
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Act
    kept.progress(0.5);
    await pumpEventQueue();

    // Assert
    expect(Jobs.byId(id).value?.progress, isNull);
  });

  test('an attempt longer than its timeout counts as timed out', () async {
    // Arrange
    final bed = await JobsBed.start(
      options: const JobsOptions(timeout: Duration(seconds: 30)),
    );
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'a', script: (context) => gate.future);
    final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await pumpEventQueue();

    // Act
    bed.clock.advance(const Duration(seconds: 30));
    await pumpEventQueue();

    // Assert
    final job = Jobs.byId(id).value!;
    expect(Scripts.contexts.single.isCancelled, isTrue);
    expect(job.state, JobState.queued);
    expect(job.error?.kind, JobErrorKind.timedOut);
    expect(Jobs.attempts(id).value.single.result, JobAttemptResult.timedOut);
    gate.complete(const JobOutcome.done());
    await Jobs.idle;
  });

  test('a timed out task still running blocks its next attempt', () async {
    // Arrange
    final bed = await JobsBed.start(
      options: const JobsOptions(timeout: Duration(seconds: 30)),
    );
    final gate = Completer<JobOutcome>();
    Scripts.on(
      label: 'a',
      script: (context) {
        return context.attempt == 1
            ? gate.future
            : Future.value(const JobOutcome.done());
      },
    );
    final id = await Jobs.enqueue(
      task: const ScriptedTask(
        label: 'a',
        retry: RetryPolicy.exponential(first: Duration(seconds: 1)),
      ),
    );
    await pumpEventQueue();
    bed.clock.advance(const Duration(seconds: 30));
    await pumpEventQueue();

    // Act
    await bed.advance(const Duration(minutes: 1));
    final blocked = Scripts.started.length;
    gate.complete(const JobOutcome.done());
    await pumpEventQueue();
    await Jobs.idle;

    // Assert
    expect(blocked, 1);
    expect(Scripts.started, hasLength(2));
    expect(Jobs.byId(id).value?.state, JobState.done);
    expect(Jobs.attempts(id).value.map((attempt) => attempt.result), [
      JobAttemptResult.timedOut,
      JobAttemptResult.done,
    ]);
  });

  test('the timeout of a task wins over the one of the options', () async {
    // Arrange
    final bed = await JobsBed.start(
      options: const JobsOptions(timeout: Duration(hours: 1)),
    );
    final gate = Completer<JobOutcome>();
    Scripts.on(label: 'a', script: (context) => gate.future);
    final id = await Jobs.enqueue(
      task: const ScriptedTask(label: 'a', limit: Duration(seconds: 5)),
    );
    await pumpEventQueue();

    // Act
    bed.clock.advance(const Duration(seconds: 5));
    await pumpEventQueue();

    // Assert
    expect(Jobs.byId(id).value?.error?.kind, JobErrorKind.timedOut);
    gate.complete(const JobOutcome.done());
    await Jobs.idle;
  });

  test('an attempt that ends in time cancels its timeout timer', () async {
    // Arrange
    final bed = await JobsBed.start(
      options: const JobsOptions(timeout: Duration(seconds: 30)),
    );

    // Act
    await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
    await Jobs.idle;

    // Assert
    expect(bed.clock.pendingTimers, 0);
  });
}
