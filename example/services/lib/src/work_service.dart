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

import 'dart:typed_data';

import 'package:fiber_services/fiber_services.dart';

import 'clock_service.dart';

part '../gen/jobs/work_service.g.dart';

const Duration _countDelay = Duration(seconds: 10);
const Duration _hashDelay = Duration(seconds: 30);

@Job(name: 'count')
final class CountJob extends JobTask {
  final int target;
  final bool isFailingOnce;
  final bool isUnique;

  const CountJob({required this.target, this.isFailingOnce = false, this.isUnique = false});

  @override
  JobKey? get unique => isUnique ? JobKey('count:$target') : null;

  @override
  RetryPolicy? get retry => isFailingOnce ? const RetryPolicy.exponential(first: Duration(seconds: 2)) : null;

  @override
  Future<JobOutcome> run(JobContext context) async {
    if (isFailingOnce && context.attempt == 1) {
      throw StateError('The first attempt fails on purpose.');
    }
    for (var step = 1; step <= target; step++) {
      if (context.isCancelled) return const JobOutcome.retry();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      context.progress(step / target);
    }
    return const JobOutcome.done();
  }
}

@Job(name: 'hash', isBackground: true)
final class HashJob extends JobTask {
  final int megabytes;
  static const int _fnvPrime = 0x01000193;
  static const int _fnvOffset = 0x811c9dc5;

  const HashJob(this.megabytes);

  @override
  Future<JobOutcome> run(JobContext context) async {
    final chunk = Uint8List(1 << 20);
    var hash = _fnvOffset;
    for (var done = 1; done <= megabytes; done++) {
      if (context.isCancelled) return const JobOutcome.retry();
      for (var index = 0; index < chunk.length; index++) {
        hash = ((hash ^ ((index + done) & 0xff)) * _fnvPrime) & 0xffffffff;
      }
      context.progress(done / megabytes);
    }
    return hash == 0 ? const JobOutcome.fail('The data hashed to zero.') : const JobOutcome.done();
  }
}

/// The jobs of the jobs screen: counts that run in the queue, and a hash computed in a worker.
abstract interface class WorkService {
  /// How many jobs wait in the queue for their turn.
  Observable<int> get pending;

  /// How many jobs completed.
  Observable<int> get done;

  /// Counts to [target] in the queue.
  Future<void> countTo(int target);

  /// Counts to [target] in the queue, once: while that count waits, asking again gives back the same job.
  Future<void> countOnceTo(int target);

  /// Counts to [target] in the queue, after a first attempt that fails and is tried again.
  Future<void> countAfterFailure(int target);

  /// Counts to [target] in the queue, ten seconds from now.
  Future<void> countLater(int target);

  /// Hashes [megabytes] of data in a worker isolate.
  Future<void> hash(int megabytes);

  /// Hashes [megabytes] of data thirty seconds from now, even with the app in the background or closed.
  Future<void> hashLater(int megabytes);
}

@Service()
final class WorkServiceImpl extends ServiceImpl implements WorkService {
  final ClockService _clock;

  WorkServiceImpl(this._clock);

  @override
  Observable<int> get pending => readPending();

  @override
  Observable<int> get done => readDone();

  @override
  Future<void> countTo(int target) => enqueueCountJob(target: target);

  @override
  Future<void> countOnceTo(int target) => enqueueCountJob(target: target, isUnique: true);

  @override
  Future<void> countAfterFailure(int target) => enqueueCountJob(target: target, isFailingOnce: true);

  @override
  Future<void> countLater(int target) => enqueueLaterCountJob(target);

  @override
  Future<void> hash(int megabytes) => enqueueHashJob(megabytes);

  @override
  Future<void> hashLater(int megabytes) => enqueueLaterHashJob(megabytes);
}

extension on WorkServiceImpl {
  Observable<int> readPending() => jobs.pending.count;

  Observable<int> readDone() => jobs.done.count;

  Future<JobId> enqueueCountJob({required int target, bool isUnique = false, bool isFailingOnce = false}) =>
      jobs.countJob.add(
        task: CountJob(target: target, isFailingOnce: isFailingOnce, isUnique: isUnique),
      );

  Future<JobId> enqueueLaterCountJob(int target) => jobs.countJob.add(
    task: CountJob(target: target),
    runAt: _clock.now().add(_countDelay),
  );

  Future<JobId> enqueueHashJob(int megabytes) => jobs.hashJob.add(task: HashJob(megabytes));

  Future<JobId> enqueueLaterHashJob(int megabytes) =>
      jobs.hashJob.add(task: HashJob(megabytes), runAt: _clock.now().add(_hashDelay));
}
