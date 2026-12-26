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
import 'dart:math';

import 'package:fiber_log/testing.dart';
import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/jobs/background/channel_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/background/wake_channel.dart';
import 'package:fiber_services/src/jobs/background/wake_listener.dart';
import 'package:fiber_services/src/jobs/background/wake_report.dart';
import 'package:fiber_services/src/jobs/background/wake_runner.dart';
import 'package:fiber_services/src/jobs/execution/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/scheduling/job_wake.dart';
import 'package:fiber_services/src/jobs/scheduling/jobs_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/no_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/system_wake.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_diagnostics.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_plan.dart';
import 'package:fiber_services/src/jobs/storage/jobs_dao.dart';
import 'package:fiber_services/testing.dart';
import 'package:flutter/services.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../support/jobs/jobs_bed.dart';
import '../../support/jobs/tasks/scripted_task.dart';
import '../../support/jobs/tasks/scripts.dart';
import '../../support/jobs/tasks/test_jobs.dart';

final DateTime _start = DateTime.utc(2026, 3, 2, 9);

const JobsOptions _inline = JobsOptions(timeout: null, workers: JobWorkers.none());

/// Records the plans the queue hands to the system.
final class _FakeWakes implements JobsWakeScheduler {
  final List<WakePlan> plans = [];

  @override
  Future<String?> connect({
    required String library,
    required String name,
    WakeDiagnostics diagnostics = const WakeDiagnostics(),
  }) async => null;

  @override
  Future<void> schedule(WakePlan plan) async => plans.add(plan);
}

/// The environment of a queue on [database] at the time of [clock].
JobsEnvironment _environment({
  required CommonDatabase? database,
  required JobsTestClock clock,
  JobsWakeScheduler wakes = const NoWakeScheduler(),
  DatabaseKeyStore? keys,
}) => JobsEnvironment(
  database: database,
  keys: keys ?? MemoryKeyStore(),
  clock: clock,
  requirements: FakeJobRequirements(),
  random: Random(7),
  wakes: wakes,
);

/// Starts the queue of the app on [database], paused when [isPaused].
Future<_FakeWakes> _startApp({
  required CommonDatabase database,
  required JobsTestClock clock,
  bool isPaused = false,
}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final wakes = _FakeWakes();
  addTearDown(() async {
    await Jobs.dispose();
    await Logan.dispose();
    Scripts.reset();
  });
  await startLogForTest(database: database);
  await Jobs.initializeWith(
    registry: testJobRegistry,
    options: _inline,
    environment: _environment(database: database, clock: clock, wakes: wakes),
    isPaused: isPaused,
  );
  return wakes;
}

/// A wake that may start attempts for a minute of real time, on a device
/// that offers [met].
SystemWake _wake({List<JobRequirement> met = const [], DateTime? startUntil}) {
  final now = DateTime.now().toUtc();
  return SystemWake(
    id: 'wake',
    deadline: now.add(const Duration(minutes: 2)),
    startUntil: startUntil ?? _start.add(const Duration(minutes: 1)),
    met: met,
  );
}

/// Drains [wake] on [database], with the clock at [clock], and answers the
/// report of a wake that ran.
Future<WakeDrained> _drain({
  required CommonDatabase database,
  required JobsTestClock clock,
  SystemWake? wake,
  Future<void>? expired,
}) async {
  final report = await drainWake(
    registry: testJobRegistry,
    wake: wake ?? _wake(),
    environment: _environment(database: database, clock: clock),
    expired: expired ?? Completer<void>().future,
    options: _inline,
  );
  return switch (report) {
    final WakeDrained drained => drained,
    WakePaused() || WakeUnavailable() => throw StateError('The wake ended as ${report.end}.'),
  };
}

/// The calls the queue made to the system side.
List<MethodCall> _systemSide() {
  final calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(wakeChannel, (call) async {
    calls.add(call);
    return null;
  });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(wakeChannel, null),
  );
  return calls;
}

/// Sends [method] with [arguments] from the system side, and gives the answer.
Future<Object?> _fromSystem({required String method, Object? arguments}) async {
  const codec = StandardMethodCodec();
  final answer = Completer<Object?>();
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
    wakeChannel.name,
    codec.encodeMethodCall(MethodCall(method, arguments)),
    (data) => answer.complete(data == null ? null : codec.decodeEnvelope(data)),
  );
  return answer.future;
}

/// A wake of the system side, which may start attempts for a minute.
Map<String, Object> _wakeMessage({String id = 'wake'}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {'id': id, 'deadline': now + 120000, 'startUntil': now + 60000, 'met': 0};
}

void main() {
  tearDown(Database.reset);

  group('the plan of the wakes', () {
    test('a background job due later asks for one wake at its time', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock);
      final later = _start.add(const Duration(hours: 1));

      // Act
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'a'),
        runAt: later,
      );
      await Jobs.idle;

      // Assert
      expect(wakes.plans.last, WakePlan([JobWake(requires: const [], at: later, isExpedited: false)]));
    });

    test('a job of the main isolate asks for no wake', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock);

      // Act
      await Jobs.enqueue(
        task: const ScriptedTask(label: 'a'),
        runAt: _start.add(const Duration(hours: 1)),
      );
      await Jobs.idle;

      // Assert
      expect(wakes.plans.last, WakePlan.empty);
    });

    test('each set of requirements gets one wake, at the earliest of its jobs', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock);
      const network = [JobRequirement.network];

      // Act
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'a', requires: network),
        runAt: _start.add(const Duration(hours: 2)),
      );
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'b', requires: network),
        runAt: _start.add(const Duration(hours: 1)),
      );
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'c', requires: [JobRequirement.charging]),
        runAt: _start.add(const Duration(hours: 3)),
      );
      await Jobs.idle;

      // Assert
      expect(
        wakes.plans.last,
        WakePlan([
          JobWake(requires: network, at: _start.add(const Duration(hours: 1)), isExpedited: false),
          JobWake(
            requires: const [JobRequirement.charging],
            at: _start.add(const Duration(hours: 3)),
            isExpedited: false,
          ),
        ]),
      );
    });

    test('a background job waiting for a job of the app asks for a wake once that one is done', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock);
      final first = await Jobs.enqueue(
        task: const ScriptedTask(label: 'first'),
        runAt: _start.add(const Duration(hours: 1)),
      );
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'second'),
        after: [first],
        runAt: _start.add(const Duration(hours: 2)),
      );
      await Jobs.idle;
      final waiting = wakes.plans.last;

      // Act
      clock.advance(const Duration(hours: 1));
      await Jobs.idle;

      // Assert
      expect(waiting, WakePlan.empty);
      expect(
        wakes.plans.last,
        WakePlan([JobWake(requires: const [], at: _start.add(const Duration(hours: 2)), isExpedited: false)]),
      );
    });

    test('an urgent background job due now asks for an expedited wake', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock, isPaused: true);

      // Act
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'a', priority: JobPriority.high),
      );
      await Jobs.idle;

      // Assert
      expect(wakes.plans.last, WakePlan([JobWake(requires: const [], at: _start, isExpedited: true)]));
    });

    test('the plan goes to the system only when it changes', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock);
      await Jobs.idle;
      final before = wakes.plans.length;

      // Act
      for (var index = 0; index < 3; index++) {
        await Jobs.enqueue(task: ScriptedTask(label: 'app $index'));
        await Jobs.idle;
      }

      // Assert
      expect(wakes.plans.length, before);
    });
  });

  group('a wake', () {
    Future<CommonDatabase> savedQueue(Future<void> Function() enqueue) async {
      final database = sqlite3.openInMemory();
      await _startApp(database: database, clock: JobsTestClock(_start), isPaused: true);
      await enqueue();
      await Jobs.dispose();
      return database;
    }

    test('runs the due background jobs and leaves the others to the app', () async {
      // Arrange
      late final JobId background;
      late final JobId app;
      late final JobId later;
      final database = await savedQueue(() async {
        background = await Jobs.enqueue(task: const BackgroundScriptedTask(label: 'background'));
        app = await Jobs.enqueue(task: const ScriptedTask(label: 'app'));
        later = await Jobs.enqueue(
          task: const BackgroundScriptedTask(label: 'later'),
          runAt: _start.add(const Duration(hours: 1)),
        );
      });
      final dao = JobsDao();
      await dao.initialize(database: database, keys: MemoryKeyStore());
      addTearDown(dao.dispose);

      // Act
      final report = await _drain(database: database, clock: JobsTestClock(_start));

      // Assert
      expect(Scripts.started, ['background']);
      expect(dao.reads.key(background).get()?.state, JobState.done);
      expect(dao.reads.key(app).get()?.state, JobState.queued);
      expect(dao.reads.key(later).get()?.state, JobState.queued);
      expect(
        report.plan,
        WakePlan([JobWake(requires: const [], at: _start.add(const Duration(hours: 1)), isExpedited: false)]),
      );
      expect(report.toMessage()['end'], 'drained');
    });

    test('leaves a job whose requirements the device did not offer', () async {
      // Arrange
      final database = await savedQueue(
        () => Jobs.enqueue(
          task: const BackgroundScriptedTask(label: 'a', requires: [JobRequirement.network]),
        ),
      );

      // Act
      final report = await _drain(database: database, clock: JobsTestClock(_start));

      // Assert
      expect(Scripts.started, isEmpty);
      expect(report.plan.wakes.single.requires, [JobRequirement.network]);
    });

    test('runs a job whose requirements the device offered', () async {
      // Arrange
      final database = await savedQueue(
        () => Jobs.enqueue(
          task: const BackgroundScriptedTask(label: 'a', requires: [JobRequirement.network]),
        ),
      );

      // Act
      final report = await _drain(
        database: database,
        clock: JobsTestClock(_start),
        wake: _wake(met: [JobRequirement.network]),
      );

      // Assert
      expect(Scripts.started, ['a']);
      expect(report.plan, WakePlan.empty);
    });

    test('starts no attempt once its time to start is over', () async {
      // Arrange
      final database = await savedQueue(() => Jobs.enqueue(task: const BackgroundScriptedTask(label: 'a')));

      // Act
      await _drain(
        database: database,
        clock: JobsTestClock(_start),
        wake: _wake(startUntil: _start),
      );

      // Assert
      expect(Scripts.started, isEmpty);
    });

    test('tells the task the time left before the system ends it', () async {
      // Arrange
      final database = await savedQueue(() => Jobs.enqueue(task: const BackgroundScriptedTask(label: 'a')));
      final wake = _wake();

      // Act
      await _drain(database: database, clock: JobsTestClock(_start), wake: wake);

      // Assert
      final remaining = Scripts.contexts.single.remaining;
      expect(remaining, isNotNull);
      expect(remaining! <= const Duration(minutes: 2), isTrue);
      expect(remaining > Duration.zero, isTrue);
    });

    test('the system ends puts its attempt back without counting it', () async {
      // Arrange
      late final JobId id;
      final database = await savedQueue(
        () async => id = await Jobs.enqueue(task: const BackgroundScriptedTask(label: 'a')),
      );
      final dao = JobsDao();
      await dao.initialize(database: database, keys: MemoryKeyStore());
      addTearDown(dao.dispose);
      final expired = Completer<void>();
      Scripts.on(
        label: 'a',
        script: (_) {
          expired.complete();
          return Completer<JobOutcome>().future;
        },
      );

      // Act
      final report = await _drain(database: database, clock: JobsTestClock(_start), expired: expired.future);

      // Assert
      final row = dao.reads.key(id).get();
      expect(row?.state, JobState.queued);
      expect(row?.attempts, 0);
      expect(row?.interruptions, 1);
      expect(report.plan.wakes.single.at, _start);
    });

    test('that cannot read the key of the database ends as unavailable and leaves the file', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      final folder = Directory.systemTemp.createTempSync('wake_database');
      addTearDown(() => folder.deleteSync(recursive: true));
      final file = File('${folder.path}/${Database.fileName}')..writeAsBytesSync(List<int>.filled(4096, 7));
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => folder.path,
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
      );

      // Act
      final report = await drainWake(
        registry: testJobRegistry,
        wake: _wake(),
        environment: _environment(database: null, clock: JobsTestClock(_start), keys: MemoryKeyStore()),
        expired: Completer<void>().future,
      );

      // Assert
      expect(report, isA<WakeUnavailable>());
      expect(report.toMessage(), {'end': 'unavailable'});
      expect(file.readAsBytesSync(), List<int>.filled(4096, 7));
      expect(folder.listSync().map((entity) => entity.path.split('/').last), [Database.fileName]);
    });
  });

  group('the writes of a wake', () {
    test('a followed read of the app sees them within two seconds', () async {
      // Arrange
      final folder = Directory.systemTemp.createTempSync('jobs_foreign');
      addTearDown(() => folder.deleteSync(recursive: true));
      final path = '${folder.path}/app.sqlite';
      final clock = JobsTestClock(_start);
      await _startApp(database: sqlite3.open(path), clock: clock, isPaused: true);
      final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
      final seen = <int>[];
      final subscription = Jobs.pending.count.stream.listen(seen.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      final other = sqlite3.open(path);
      addTearDown(other.close);
      other.execute("UPDATE jobs_jobs SET state = 'cancelled', active_key = NULL WHERE id = ?", [id.value]);

      // Act
      clock.advance(const Duration(seconds: 2));
      await pumpEventQueue();

      // Assert
      expect(seen.last, 0);
    });

    test('an app the system cannot wake does not look for them', () async {
      // Arrange
      final folder = Directory.systemTemp.createTempSync('jobs_foreign');
      addTearDown(() => folder.deleteSync(recursive: true));
      final path = '${folder.path}/app.sqlite';
      final bed = await JobsBed.start(database: sqlite3.open(path), isPaused: true);
      final id = await Jobs.enqueue(task: const ScriptedTask(label: 'a'));
      final seen = <int>[];
      final subscription = Jobs.pending.count.stream.listen(seen.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      final other = sqlite3.open(path);
      addTearDown(other.close);
      other.execute("UPDATE jobs_jobs SET state = 'cancelled', active_key = NULL WHERE id = ?", [id.value]);

      // Act
      bed.clock.advance(const Duration(seconds: 2));
      await pumpEventQueue();

      // Assert
      expect(seen.last, 1);
    });
  });

  group('the channel of the plugin', () {
    test('connecting gives the entry point, then says the app is ready', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      final calls = _systemSide();

      // Act
      await const ChannelWakeScheduler().connect(library: 'package:app/gen/services.g.dart', name: 'run');

      // Assert
      expect(calls.map((call) => call.method).toList(), ['setEntryPoint', 'ready']);
      expect(calls.first.arguments, {
        'library': 'package:app/gen/services.g.dart',
        'name': 'run',
        'diagnostics': const WakeDiagnostics().toMessage(),
      });
      expect(calls.last.arguments, {'isApp': true});
    });

    test('the options of the logs, the timings and the crashes reach the wakes', () async {
      // Arrange
      const diagnostics = WakeDiagnostics(
        log: LogOptions(keepFor: Duration(days: 7)),
        chrono: ChronoOptions(isEnabled: false, keepFor: Duration(days: 3), maxCalls: 50),
        blackbox: BlackboxOptions(keepFor: Duration(days: 2), maxCrashes: 9, maxPerMinute: 4),
      );
      final message = {..._wakeMessage(), 'diagnostics': diagnostics.toMessage()};

      // Act
      final wake = SystemWake.fromMessage(message);

      // Assert
      expect(wake.diagnostics, diagnostics);
      expect(wake.diagnostics.log.keepFor, const Duration(days: 7));
    });

    test('a wake without options keeps the defaults, 30 days at most', () {
      // Arrange
      final message = _wakeMessage();

      // Act
      final wake = SystemWake.fromMessage(message);

      // Assert
      expect(wake.diagnostics, const WakeDiagnostics());
      expect(wake.diagnostics.chrono.effectiveKeepFor, ChronoOptions.maxKeepFor);
      expect(wake.diagnostics.blackbox.effectiveKeepFor, BlackboxOptions.maxKeepFor);
    });

    test('a plan goes to the system side as its message', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      final calls = _systemSide();
      final plan = WakePlan([
        JobWake(requires: const [JobRequirement.network], at: _start, isExpedited: true),
      ]);

      // Act
      await const ChannelWakeScheduler().schedule(plan);

      // Assert
      expect(calls.single.method, 'schedule');
      expect(calls.single.arguments, {
        'wakes': [
          {'mask': JobRequirement.network.bit, 'at': _start.millisecondsSinceEpoch, 'isExpedited': true},
        ],
      });
    });

    test('a wake sent to the app runs in its queue and answers the next wakes', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      await _startApp(database: sqlite3.openInMemory(), clock: clock, isPaused: true);
      await Jobs.enqueue(task: const BackgroundScriptedTask(label: 'due'));
      final later = _start.add(const Duration(hours: 1));
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'later'),
        runAt: later,
      );
      _systemSide();
      await listenForWakesInApp();
      Jobs.resume();

      // Act
      final answer = await _fromSystem(method: 'runWake', arguments: _wakeMessage());

      // Assert
      expect(Scripts.started, ['due']);
      expect(answer, {
        'end': 'drained',
        'wakes': [
          {'mask': 0, 'at': later.millisecondsSinceEpoch, 'isExpedited': false},
        ],
      });
    });

    test('a wake sent to a paused app runs nothing, and the app gives its wakes again on resume', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      final wakes = await _startApp(database: sqlite3.openInMemory(), clock: clock, isPaused: true);
      await Jobs.enqueue(
        task: const BackgroundScriptedTask(label: 'a'),
        runAt: _start.add(const Duration(hours: 1)),
      );
      await Jobs.idle;
      final before = wakes.plans.length;
      _systemSide();
      await listenForWakesInApp();

      // Act
      final answer = await _fromSystem(method: 'runWake', arguments: _wakeMessage());
      Jobs.resume();
      await Jobs.idle;

      // Assert
      expect(answer, {'end': 'paused'});
      expect(Scripts.started, isEmpty);
      expect(wakes.plans.length, before + 1);
    });

    test('a wake sent once the queue is gone asks to try later', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      _systemSide();
      await listenForWakesInApp();

      // Act
      final answer = await _fromSystem(method: 'runWake', arguments: _wakeMessage());

      // Assert
      expect(answer, {'end': 'unavailable'});
    });

    test('the system side ending a wake puts its attempt back', () async {
      // Arrange
      final clock = JobsTestClock(_start);
      await _startApp(database: sqlite3.openInMemory(), clock: clock, isPaused: true);
      final id = await Jobs.enqueue(task: const BackgroundScriptedTask(label: 'a'));
      final started = Completer<void>();
      Scripts.on(
        label: 'a',
        script: (_) {
          started.complete();
          return Completer<JobOutcome>().future;
        },
      );
      _systemSide();
      await listenForWakesInApp();
      Jobs.resume();
      final answer = _fromSystem(
        method: 'runWake',
        arguments: _wakeMessage(id: 'w1'),
      );
      await started.future;

      // Act
      await _fromSystem(method: 'expireWake', arguments: 'w1');
      await _fromSystem(method: 'expireWake', arguments: 'unknown');

      // Assert
      expect(await answer, containsPair('end', 'drained'));
      expect(Jobs.byId(id).value?.state, JobState.queued);
    });

    test('an unknown call from the system side gets no answer', () async {
      // Arrange
      TestWidgetsFlutterBinding.ensureInitialized();
      _systemSide();
      await listenForWakesInApp();

      // Act
      final answer = await _fromSystem(method: 'other');

      // Assert
      expect(answer, isNull);
    });
  });
}
