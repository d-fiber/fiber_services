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
import 'dart:isolate';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/jobs/execution/engine/current_engine.dart';
import 'package:fiber_services/src/jobs/execution/workers/worker_pool.dart';
import 'package:fiber_services/testing.dart';
import 'package:flutter/services.dart';
import 'package:sqlite3/sqlite3.dart' hide Database;

import '../../support/jobs/tasks/background_tasks.dart';
import '../../support/jobs/tasks/path_plugin.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';
import '../../support/jobs/tasks/test_jobs.dart';

Future<void> _start([JobsOptions options = const JobsOptions()]) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  addTearDown(() async {
    await Jobs.dispose();
    Scripts.reset();
  });
  await startJobsForTest(registry: TestJobs.registry, options: options);
}

WorkerPool get _pool => CurrentEngine.require().workers as WorkerPool;

Future<void> _until(bool Function() condition) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > const Duration(seconds: 10)) {
      fail('The condition did not hold within 10 seconds.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<String?> _reasonOf(JobTask task) async {
  final id = await Jobs.enqueue(task: task);
  await Jobs.idle;
  return Jobs.byId(id).value?.error?.message;
}

Future<bool> _answers(Isolate isolate) async {
  final port = ReceivePort();
  isolate.ping(port.sendPort, response: true);
  final answer = await port.first.timeout(const Duration(milliseconds: 500), onTimeout: () => false);
  port.close();
  return answer == true;
}

void main() {
  test('a background task runs in a worker isolate, not the main one', () async {
    // Arrange
    await _start();

    // Act
    final name = await _reasonOf(const ProbeTask(probe: Probe.isolateName));

    // Assert
    expect(name, 'jobs worker 1');
    expect(Isolate.current.debugName, isNot(name));
  });

  test('the progress and the cancel of a background task cross the '
      'ports', () async {
    // Arrange
    await _start();
    final id = await Jobs.enqueue(task: const ProbeTask(probe: Probe.progressUntilCancelled));
    await _until(() => Jobs.byId(id).value?.progress == 0.5);

    // Act
    final isRunningBefore = await Jobs.cancel(id);
    await Jobs.idle;

    // Assert
    expect(isRunningBefore, isTrue);
    expect(Jobs.byId(id).value?.state, JobState.cancelled);
    expect(Jobs.byId(id).value?.progress, isNull);
    expect(Jobs.attempts(id).value.single.result, JobAttemptResult.cancelled);
  });

  test('a background task past its timeout is stopped with its worker, '
      'and the next one gets a new worker', () async {
    // Arrange
    await _start();
    final id = await Jobs.enqueue(
      task: const ProbeTask(probe: Probe.spinForever, limit: Duration(milliseconds: 200)),
    );

    // Act
    await Jobs.idle;
    final next = await _reasonOf(const ProbeTask(probe: Probe.isolateName));

    // Assert
    final job = Jobs.byId(id).value!;
    expect(job.state, JobState.failed);
    expect(job.error?.kind, JobErrorKind.timedOut);
    expect(next, 'jobs worker 2');
  });

  test('the pool runs no more workers than its size, and the tasks of the '
      'main isolate start while every worker is busy', () async {
    // Arrange
    await _start(const JobsOptions(concurrency: 4, workers: JobWorkers(2), timeout: null));
    final busy = [
      for (var index = 0; index < 4; index++)
        await Jobs.enqueue(task: const BackgroundSpinTask(Duration(milliseconds: 150))),
    ];
    await Jobs.enqueue(
      task: const ScriptedTask(label: 'main', priority: JobPriority.low),
    );
    var mostWorkers = 0;
    var mostRunning = 0;
    final watching = Timer.periodic(const Duration(milliseconds: 2), (_) {
      mostWorkers = mostWorkers < _pool.count ? _pool.count : mostWorkers;
      final running = Jobs.running.count.value;
      mostRunning = mostRunning < running ? running : mostRunning;
    });
    addTearDown(watching.cancel);

    // Act
    await _until(() => Scripts.started.contains('main'));
    final doneWhenMainStarted = Jobs.done.count.value;
    await Jobs.idle;
    watching.cancel();

    // Assert
    expect(mostWorkers, lessThanOrEqualTo(2));
    expect(mostRunning, lessThanOrEqualTo(3));
    expect(doneWhenMainStarted, lessThan(4));
    for (final id in busy) {
      expect(Jobs.byId(id).value?.state, JobState.done);
    }
  });

  test('a worker that dies fails its attempt as crashed and is '
      'replaced', () async {
    // Arrange
    await _start();
    final id = await Jobs.enqueue(task: const ProbeTask(probe: Probe.crash));

    // Act
    await Jobs.idle;
    final next = await _reasonOf(const ProbeTask(probe: Probe.isolateName));

    // Assert
    final job = Jobs.byId(id).value!;
    expect(job.state, JobState.failed);
    expect(job.error?.kind, JobErrorKind.crashed);
    expect(job.error?.message, contains('The worker broke.'));
    expect(Jobs.attempts(id).value.single.result, JobAttemptResult.crashed);
    expect(next, 'jobs worker 2');
  });

  test('the error of a worker that dies is kept as an isolate crash', () async {
    // Arrange
    await Blackbox.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Blackbox.instance.dispose);
    await _start();

    // Act
    await Jobs.enqueue(task: const ProbeTask(probe: Probe.crash));
    await Jobs.idle;

    // Assert
    final crash = Blackbox.instance.latest(1).value.single;
    expect(crash.kind, CrashKind.isolate);
    expect(crash.message, contains('The worker broke.'));
    expect(crash.isFatal, isFalse);
  });

  test('the error of a worker that dies is kept with its type, its message and its job', () async {
    // Arrange
    await Chrono.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Chrono.instance.dispose);
    await Blackbox.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Blackbox.instance.dispose);
    await _start();

    // Act
    await Jobs.enqueue(task: const ProbeTask(probe: Probe.crash));
    await Jobs.idle;

    // Assert
    final crash = Blackbox.instance.latest(1).value.single;
    expect(crash.type, 'StateError');
    expect(crash.message, 'Bad state: The worker broke.');
    expect(crash.stack, isNotNull);
    expect(crash.service, 'Job');
    expect(crash.method, 'probe');
    expect(crash.call, isNotNull);
  });

  test('a worker that stops without an error during an attempt is kept as a crash', () async {
    // Arrange
    await Chrono.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Chrono.instance.dispose);
    await Blackbox.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Blackbox.instance.dispose);
    await _start();
    final id = await Jobs.enqueue(task: const ProbeTask(probe: Probe.exit));

    // Act
    await Jobs.idle;

    // Assert
    final crash = Blackbox.instance.latest(1).value.single;
    expect(Jobs.byId(id).value?.error?.kind, JobErrorKind.crashed);
    expect(crash.kind, CrashKind.isolate);
    expect(crash.type, 'IsolateExit');
    expect(crash.message, 'The worker isolate stopped during the attempt.');
    expect(crash.service, 'Job');
    expect(crash.method, 'probe');
  });

  test('a worker stopped on purpose is not kept as a crash', () async {
    // Arrange
    await Blackbox.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Blackbox.instance.dispose);
    await _start();

    // Act
    await Jobs.enqueue(
      task: const ProbeTask(probe: Probe.spinForever, limit: Duration(milliseconds: 200)),
    );
    await Jobs.idle;

    // Assert
    expect(Blackbox.instance.all.value, isEmpty);
  });

  test('a run in a worker is timed as a job from the main isolate', () async {
    // Arrange
    await Chrono.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Chrono.instance.dispose);
    await _start();

    // Act
    await Jobs.enqueue(task: const ProbeTask(probe: Probe.isolateName));
    await Jobs.idle;
    Chrono.instance.flush();

    // Assert
    final call = Chrono.instance.ofMethod(service: 'Job', method: 'probe').value.single;
    expect(call.origin, CallOrigin.job);
    expect(call.job, 'probe');
    expect(call.parent, isNull);
    expect(call.errorType, isNull);
  });

  test('a worker that dies is timed as a failed job', () async {
    // Arrange
    await Chrono.instance.initialize(database: sqlite3.openInMemory(), keys: MemoryKeyStore());
    addTearDown(Chrono.instance.dispose);
    await _start();

    // Act
    await Jobs.enqueue(task: const ProbeTask(probe: Probe.crash));
    await Jobs.idle;
    Chrono.instance.flush();

    // Assert
    final call = Chrono.instance.ofMethod(service: 'Job', method: 'probe').value.first;
    expect(call.errorType, 'RemoteError');
  });

  test('the workers stop once no background task is ready', () async {
    // Arrange
    await _start();
    await Jobs.enqueue(task: const ProbeTask(probe: Probe.isolateName));

    // Act
    await Jobs.idle;

    // Assert
    expect(_pool.count, 0);
  });

  test('dispose kills every worker', () async {
    // Arrange
    await _start();
    final id = await Jobs.enqueue(task: const ProbeTask(probe: Probe.progressUntilCancelled));
    await _until(() => Jobs.byId(id).value?.progress == 0.5);
    final isolates = _pool.isolates;
    final isAnsweredBefore = await _answers(isolates.single);

    // Act
    await Jobs.dispose();

    // Assert
    expect(isAnsweredBefore, isTrue);
    expect(await _answers(isolates.single), isFalse);
  });

  test('a worker reaches the plugins through the token of the root '
      'isolate', () async {
    // Arrange
    await _start(const JobsOptions(workerSetup: installFakePathPlugin));

    // Act
    final reason = await _reasonOf(const ProbeTask(probe: Probe.plugin));

    // Assert
    expect(RootIsolateToken.instance, isNotNull);
    expect(reason, '${FakePathPlugin.folder} BackgroundIsolateBinaryMessenger');
  });

  test('without workers, a background task runs on the main isolate, as '
      'on the web', () async {
    // Arrange
    await _start(const JobsOptions(workers: JobWorkers.none()));

    // Act
    final name = await _reasonOf(const ProbeTask(probe: Probe.isolateName));

    // Assert
    expect(name, Isolate.current.debugName ?? '');
  });
}
