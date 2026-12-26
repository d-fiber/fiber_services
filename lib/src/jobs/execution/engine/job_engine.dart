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

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_index.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_end.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_host.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/job_admission.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/job_request.dart';
import 'package:fiber_services/src/jobs/execution/engine/admission/periodic_schedule.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/attempt_recorder.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/attempt_starter.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/progress_batch.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/running_job.dart';
import 'package:fiber_services/src/jobs/execution/engine/attempts/running_jobs.dart';
import 'package:fiber_services/src/jobs/execution/engine/foreign_writes.dart';
import 'package:fiber_services/src/jobs/execution/engine/jobs_environment.dart';
import 'package:fiber_services/src/jobs/execution/engine/lease_heartbeat.dart';
import 'package:fiber_services/src/jobs/execution/engine/picking/pick_scheduler.dart';
import 'package:fiber_services/src/jobs/execution/engine/picking/wake_timer.dart';
import 'package:fiber_services/src/jobs/execution/engine/transitions/job_transitions.dart';
import 'package:fiber_services/src/jobs/execution/hosts/attempt_hosts.dart';
import 'package:fiber_services/src/jobs/execution/requirements/requirement_follower.dart';
import 'package:fiber_services/src/jobs/lease/lease_owner.dart';
import 'package:fiber_services/src/jobs/lease/lease_takeover.dart';
import 'package:fiber_services/src/jobs/lease/presence/engine_presence.dart'
    if (dart.library.js_interop) 'package:fiber_services/src/jobs/lease/presence/engine_presence_web.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/identity/job_name.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/scheduling/jobs_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/no_wake_scheduler.dart';
import 'package:fiber_services/src/jobs/scheduling/system_wake.dart';
import 'package:fiber_services/src/jobs/scheduling/wake_plan.dart';
import 'package:fiber_services/src/jobs/storage/feed/jobs_feed.dart';
import 'package:fiber_services/src/jobs/storage/job_store.dart';
import 'package:fiber_services/src/jobs/storage/jobs_dao.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:fiber_services/src/jobs/support/clock/jobs_clock.dart';
import 'package:fiber_services/src/jobs/support/log/job_log.dart';
import 'package:fiber_services/src/jobs/support/log/try_write.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart';

/// The scheduler of the queue: picks the ready jobs, the most urgent first,
/// runs them, and records how each attempt ended.
///
/// It picks after each change (an enqueue, an attempt that ended, a
/// requirement met, a job due). What may enter the queue is decided by
/// [JobAdmission], what an ended attempt means by [AttemptRecorder], and
/// how a job moves between states by [JobTransitions].
@internal
final class JobEngine with Initializable {
  /// How many more ready jobs a pick reads while every worker is busy, so
  /// that the tasks of the main isolate behind background ones still
  /// start.
  static const int _blockedWindow = 32;

  /// How many attempts in a row the system may stop before the next one
  /// counts as a failed attempt.
  static const int maxInterruptions = 3;

  /// The saved jobs, read and written through their DAO.
  final JobStore store;

  /// The kinds of jobs the app runs.
  final JobIndex index;

  /// How the jobs run.
  final JobsOptions options;

  /// Where the time and the timers come from.
  final JobsClock clock;

  /// The run of the system this engine drains, `null` for the engine of
  /// the app.
  final SystemWake? wake;
  final AttemptHosts _hosts;
  final JobsWakeScheduler _wakes;
  late final List<JobName> _backgroundNames = [
    for (final type in index.registry.types)
      if (type.isBackground) type.name,
  ];
  WakePlan? _pushedPlan;
  final RunningJobs _running = RunningJobs();
  late final PickScheduler _picks;
  late final RequirementFollower _requirements;
  late final WakeTimer _wake;
  late final JobTransitions _transitions;
  late final JobAdmission _admission;
  late final PeriodicSchedule _periodic;
  late final AttemptRecorder _recorder;
  late final AttemptStarter _starter;
  late final ProgressBatch _progress;
  late final LeaseTakeover _takeover;
  late final LeaseHeartbeat _heartbeat;
  late final ForeignWrites _foreignWrites;
  final EnginePresence _presence;

  /// The database file and the key store [initialize] sets the tables up
  /// with, `null` and the key store of the system in the app.
  final CommonDatabase? _database;
  final DatabaseKeyStore _keys;
  DateTime? _foreignLeaseEnd;
  bool _isPaused = false;
  bool _isDisposed = false;

  /// How many queued jobs have a name no kind of [index] knows, which a
  /// pick reads past: they wait for a version of the app that knows them.
  int _unknownQueued = 0;

  /// An engine of [store], running the kinds of [index] with [options],
  /// reading the time, the requirements and the randomness of the retry waits
  /// from [environment].
  JobEngine({
    required this.store,
    required this.index,
    required this.options,
    required JobsEnvironment environment,
    this.wake,
  }) : clock = environment.clock,
       _database = environment.database,
       _keys = environment.keys,
       _presence = environment.presence,
       _wakes = environment.wakes,
       _hosts = AttemptHosts(registry: index.registry, options: options, services: environment.services) {
    _takeover = LeaseTakeover(
      me: store.owner,
      isOneProcessPerApp: _presence.isOneProcessPerApp,
      isEngineAlive: _presence.isAlive,
    );
    _picks = PickScheduler(onPick: _pick, isWorking: () => _running.count > 0);
    _requirements = RequirementFollower(source: environment.requirements, onChange: _picks.schedule);
    _wake = WakeTimer(clock: clock, onWake: _picks.schedule);
    _transitions = JobTransitions(store: store, requirements: _requirements);
    _admission = JobAdmission(
      index: index,
      store: store,
      transitions: _transitions,
      requirements: _requirements,
      defaultRetry: options.retry,
      clock: clock,
    );
    _periodic = PeriodicSchedule(index: index, store: store, admission: _admission, transitions: _transitions);
    _recorder = AttemptRecorder(store: store, transitions: _transitions, random: environment.random);
    _starter = AttemptStarter(
      index: index,
      store: store,
      transitions: _transitions,
      hosts: _hosts,
      onFailedAtOnce: _picks.scheduleAfterWork,
      deadline: wake?.deadline,
    );
    _progress = ProgressBatch(store: store, running: _running);
    _heartbeat = LeaseHeartbeat(
      store: store,
      clock: clock,
      running: _running,
      onBeat: _recover,
      afterBeat: _picks.schedule,
    );
    _foreignWrites = ForeignWrites(store: store, clock: clock, onChange: _picks.schedule);
  }

  /// An engine of the kinds of [registry], run as [options] say, on the
  /// tables of the jobs that [initialize] sets up through [environment].
  ///
  /// Throws a `JobsException`: of code `JobsErrorCode.invalidOptions` for
  /// options out of their bounds, and `unknownJob` when two kinds of
  /// [registry] share a name.
  ///
  /// With [wake], the engine drains the background jobs for a run of the
  /// system: it leaves the housekeeping to the app, starts no attempt
  /// after `SystemWake.startUntil`, and keeps no wake of its own.
  factory JobEngine.of({
    required JobRegistry registry,
    required JobsOptions options,
    required JobsEnvironment environment,
    SystemWake? wake,
  }) {
    if (!options.isValid) {
      throw const JobsException(
        code: JobsErrorCode.invalidOptions,
        message:
            'The options of the jobs are out of their bounds: a concurrency '
            'of at least 1, a retry policy with attempts, a positive timeout '
            'and keepFinishedFor, and a count of workers that is not '
            'negative.',
      );
    }
    final index = JobIndex(registry);
    final presence = environment.presence;
    final owner = LeaseOwner(process: presence.process, engine: presence.newEngine());
    return JobEngine(
      store: JobStore(dao: JobsDao(), feed: JobsFeed(), owner: owner),
      index: index,
      options: options,
      environment: environment,
      wake: wake,
    );
  }

  /// Sets the tables up through the environment and starts the engine,
  /// paused when [isPaused].
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.unavailable` when the
  /// database cannot be set up or the engine cannot start, with what failed
  /// as its cause; nothing is kept then.
  Future<void> initialize({required bool isPaused}) => initializing(() async {
    try {
      await store.dao.initialize(database: _database, keys: _keys);
    } on Object catch (failure, stackTrace) {
      throw JobsException.of(failure: failure, stackTrace: stackTrace, action: 'be opened');
    }
    try {
      start(isPaused: isPaused);
    } on Object catch (failure, stackTrace) {
      await _stop();
      await store.dao.dispose();
      throw JobsException.of(failure: failure, stackTrace: stackTrace, action: 'be started');
    }
  });

  /// Whether the engine starts no new attempt.
  bool get isPaused => _isPaused;

  /// The requirements followed now, in the order of
  /// [JobRequirement.values], for the tests of the lazy listening.
  List<JobRequirement> get followedRequirements => [
    for (final requirement in JobRequirement.values)
      if (_requirements.followed.contains(requirement)) requirement,
  ];

  /// Whether a timer waits for the next job due.
  bool get isWakeTimerOn => _wake.isActive;

  /// Where the background tasks run, for the tests of the pool.
  AttemptHost get workers => _hosts.background;

  /// Settles what the last launch left: puts back in the queue the jobs it
  /// left running, deletes what is older than
  /// `JobsOptions.keepFinishedFor`, counts the queued jobs of a name no
  /// kind knows, which wait, schedules the periodic kinds and
  /// cancels the periodic jobs no kind schedules anymore, follows the
  /// requirements of the queued jobs, then starts picking jobs unless
  /// [isPaused].
  ///
  /// Throws a `JobsException` when [PeriodicSchedule] refuses a periodic
  /// task.
  void start({required bool isPaused}) {
    final now = clock.now();
    _presence.enter(store.owner.engine);
    if (_wakes is! NoWakeScheduler) {
      _foreignWrites.followWhileFollowed();
    }
    _foreignWrites.markRead();
    _recover(now);
    if (wake == null) {
      store.purge(now.subtract(options.keepFinishedFor));
      _periodic.schedule(now);
    }
    _unknownQueued = store.dao.reads.state(JobState.queued).get().where((row) => index.named(row.name) == null).length;
    _requirements.follow([
      for (final requirement in JobRequirement.values)
        if (store.dao.reads.anyQueuedRequiring(requirement)) requirement,
    ]);
    _isPaused = isPaused;
    _picks.schedule();
  }

  /// Stops starting new attempts: the running ones go on.
  void pause() {
    _isPaused = true;
    _wake.cancel();
  }

  /// Starts picking jobs again after [pause].
  void resume() {
    _isPaused = false;
    checkForeignWrites();
    _picks.schedule();
  }

  /// Reads again what another engine wrote since the last check, such as a
  /// wake the system ran while the app was in the background: the reads
  /// are told, and the queue picks again.
  void checkForeignWrites() => _foreignWrites.check();

  /// Stops every running attempt because the system ends the time it gave:
  /// each task is asked to stop, then given [grace] to answer, in real
  /// time, as the system counts it. An attempt
  /// still running after it goes back to the queue as if it never started,
  /// without counting, unless the system already stopped the job
  /// [maxInterruptions] times in a row: then it counts as failed.
  ///
  /// No attempt starts afterwards, as after [pause].
  Future<void> interrupt({required Duration grace}) async {
    pause();
    final current = [..._running.current];
    if (current.isEmpty) return;
    for (final running in current) {
      running.run.cancel();
    }
    final waited = Completer<void>();
    final timer = Timer(grace, waited.complete);
    await Future.any([
      Future.wait([for (final running in current) running.ended]),
      waited.future,
    ]);
    timer.cancel();
    final now = clock.now();
    for (final running in [..._running.current]) {
      _running.remove(running);
      running.timeout?.cancel();
      if (!running.run.stop()) {
        _running.abandon(running);
      }
      tryWrite(
        action: 'put back an interrupted job',
        write: () {
          store.dao.transaction(() {
            if (!store.holds(running.row.id)) return;
            final count = running.row.interruptions + 1;
            if (count > maxInterruptions) {
              _recorder.record(running: running, end: AttemptInterrupted(count), now: now, startedAt: now);
              return;
            }
            store.putBack(
              id: running.row.id,
              attempt: running.attempt,
              attempts: running.number - 1,
              now: now,
              interruptions: count,
            );
          });
        },
      );
    }
  }

  /// Keeps [request] in the queue, and answers the id of its job.
  ///
  /// Throws a `JobsException` when [JobAdmission] refuses it.
  JobId enqueue(JobRequest request) {
    final id = _admission.admit(request);
    _picks.schedule();
    return id;
  }

  /// Cancels the job [id]: at once when it is queued, with the jobs that
  /// wait for it, or once its running attempt returns. Answers whether
  /// the job was queued or running.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.jobNotFound` when no
  /// job has the id.
  bool cancel(JobId id) {
    final row = store.require(id);
    switch (row.state) {
      case JobState.queued:
        final now = clock.now();
        store.dao.transaction(() => _transitions.end(row: row, state: JobState.cancelled, now: now));
        _picks.schedule();
        return true;
      case JobState.running:
        final running = _running.of(id);
        if (running == null) return false;
        running
          ..isCancelRequested = true
          ..run.cancel();
        return true;
      case JobState.done || JobState.failed || JobState.cancelled:
        return false;
    }
  }

  /// Queues the failed or cancelled job [id] again, as new.
  ///
  /// Throws a `JobsException` when [JobAdmission.readmit] refuses it.
  void retry(JobId id) {
    _admission.readmit(id);
    _picks.schedule();
  }

  /// Whether a background job is ready to start in the [wake] this engine
  /// drains: due, its requirements met, before `SystemWake.startUntil`.
  bool get hasWakeWork {
    final now = clock.now();
    if (wake case final wake? when !now.isBefore(wake.startUntil)) return false;
    return store.dao.reads
        .readyAmong(names: _backgroundNames, now: now, unmetMask: _requirements.unmetMask, limit: 1)
        .isNotEmpty;
  }

  /// How many attempts run now.
  int get runningCount => _running.count;

  /// The wakes the system should keep now for the background jobs.
  WakePlan wakePlan() => WakePlan(store.dao.reads.wakesAmong(names: _backgroundNames, now: clock.now()));

  /// Gives the system the wakes of [wakePlan] when they changed since the
  /// last time.
  void pushWakePlan() {
    if (_backgroundNames.isEmpty && _pushedPlan != null) return;
    final plan = wakePlan();
    if (plan == _pushedPlan) return;
    _pushedPlan = plan;
    unawaited(
      _wakes.schedule(plan).catchError((Object failure, StackTrace stackTrace) {
        JobLog.unavailable(action: 'keep the wakes of the background jobs', failure: failure, stackTrace: stackTrace);
      }),
    );
  }

  /// Forgets the wakes given to the system, so that the next
  /// [pushWakePlan] gives them again: the system dropped them.
  void forgetPushedPlan() => _pushedPlan = null;

  /// Completes once no attempt runs and no pick is pending, for the tests.
  Future<void> settle() async {
    for (;;) {
      await Future<void>.microtask(() {});
      if (_picks.isYielding) {
        await Future<void>.delayed(Duration.zero);
        continue;
      }
      if (_picks.isScheduled) continue;
      final endings = [for (final running in _running.current) running.ended];
      if (endings.isEmpty) return;
      await Future.wait(endings);
    }
  }

  /// Stops the engine: no attempt starts anymore, the timers are
  /// cancelled, the requirements are no longer followed, and each running
  /// attempt is cancelled and its job put back in the queue as if the
  /// attempt never started. Completes once the workers are stopped and the
  /// lease of the database is released.
  Future<void> dispose() => disposing(() async {
    await _stop();
    await store.dao.dispose();
  });

  /// Stops the engine, as [dispose] does, without releasing the tables.
  Future<void> _stop() {
    _isDisposed = true;
    _heartbeat.dispose();
    _foreignWrites.dispose();
    _presence.leave(store.owner.engine);
    _wake.cancel();
    _picks.dispose();
    _requirements.dispose();
    final now = clock.now();
    for (final running in _running.current) {
      running.timeout?.cancel();
      running.run
        ..cancel()
        ..close();
      tryWrite(
        action: 'put back a running job',
        write: () {
          store.dao.transaction(() {
            if (!store.holds(running.row.id)) return;
            store.putBack(id: running.row.id, attempt: running.attempt, attempts: running.number - 1, now: now);
          });
        },
      );
    }
    for (final running in _running.abandoned) {
      running.run.close();
    }
    _running.clear();
    _progress.close();
    store.feed.close();
    return _hosts.dispose();
  }

  void _pick() {
    tryWrite(
      action: 'pick the next jobs',
      write: () {
        _requirements.release(store.dao.reads.anyQueuedRequiring);
        if (_foreignLeaseEnd case final end? when !end.isAfter(clock.now())) {
          _recover(clock.now());
        }
        if (!_isPaused) {
          _startReady();
        }
        if (!_running.anyOn(_hosts.background)) {
          _hosts.background.release();
        }
        if (_running.count == 0) {
          _heartbeat.stop();
        }
        _setWake();
      },
    );
  }

  /// Starts the ready jobs there is room for: writes their starts in one
  /// transaction, then runs them.
  void _startReady() {
    final free = options.concurrency - _running.count;
    if (free <= 0) return;
    final now = clock.now();
    if (wake case final wake? when !now.isBefore(wake.startUntil)) return;
    final started = store.dao.transaction(() => _writeStarts(free: free, now: now));
    for (final running in started) {
      _launch(running: running, startedAt: now);
    }
  }

  /// Writes the starts of up to [free] ready jobs at [now], skipping the
  /// background ones once every worker is busy, and answers them.
  List<RunningJob> _writeStarts({required int free, required DateTime now}) {
    var workerRoom = _hosts.background.room;
    final window = free + _running.abandonedCount + _unknownQueued + (workerRoom > 0 ? 0 : _blockedWindow);
    final started = <RunningJob>[];
    final ready = wake == null
        ? store.dao.reads.ready(now: now, unmetMask: _requirements.unmetMask, limit: window)
        : store.dao.reads.readyAmong(
            names: _backgroundNames,
            now: now,
            unmetMask: _requirements.unmetMask,
            limit: window,
          );
    for (final id in ready) {
      if (started.length == free) break;
      if (_running.isAbandoned(id)) continue;
      final row = store.dao.reads.key(id).get();
      if (row == null || index.named(row.name) == null) continue;
      final host = _starter.hostOf(row);
      final isBackground = host == _hosts.background;
      if (isBackground && workerRoom == 0) continue;
      if (_starter.start(row: row, host: host, now: now) case final running?) {
        started.add(running);
        if (isBackground) {
          workerRoom--;
        }
      }
    }
    return started;
  }

  /// Runs [running], started at [startedAt], on its host, with the timeout
  /// of its task or of the options.
  void _launch({required RunningJob running, required DateTime startedAt}) {
    _running.add(running);
    running.run = running.host.launch(
      order: running.order,
      onProgress: (progress) => _progress.add(attempt: running, progress: progress),
    );
    if (running.order.task.timeout ?? options.timeout case final timeout?) {
      running.timeout = clock.schedule(
        after: timeout,
        callback: () => _timeOut(running: running, after: timeout),
      );
    }
    running.row.log.started(running.number);
    _heartbeat.beatLater();
    unawaited(_follow(running: running, startedAt: startedAt));
  }

  /// Takes over the jobs another engine left running, as [LeaseTakeover]
  /// allows at [now].
  ///
  /// A job left to an engine of another process until its lease runs out
  /// is looked at again then.
  void _recover(DateTime now) {
    DateTime? foreignEnd;
    _recorder.recover(
      now: now,
      canTake: (row) {
        if (_takeover.canTake(owner: row.leaseOwner, until: row.leaseUntil, now: now)) return true;
        final until = row.leaseUntil;
        if (until != null &&
            row.leaseOwner != store.owner.value &&
            (foreignEnd == null || until.isBefore(foreignEnd!))) {
          foreignEnd = until;
        }
        return false;
      },
    );
    _foreignLeaseEnd = foreignEnd;
  }

  Future<void> _follow({required RunningJob running, required DateTime startedAt}) async {
    final end = await running.run.ended;
    _ended(running: running, end: end, startedAt: startedAt);
    running.markEnded();
  }

  void _ended({required RunningJob running, required AttemptEnd end, required DateTime startedAt}) {
    if (_isDisposed) return;
    if (_running.release(running)) {
      _picks.scheduleAfterWork();
      return;
    }
    if (!_running.isCurrent(running)) return;
    _running.remove(running);
    running.timeout?.cancel();
    running.run.close();
    _record(running: running, end: end, startedAt: startedAt);
  }

  /// Ends the attempt of [running] once it ran [after] that long: a worker
  /// is killed, while a task of the main isolate runs on, given up on.
  void _timeOut({required RunningJob running, required Duration after}) {
    if (_isDisposed || !_running.isCurrent(running)) return;
    _running.remove(running);
    if (!running.run.stop()) {
      _running.abandon(running);
    }
    _record(running: running, end: AttemptTimedOut(after), startedAt: null);
  }

  /// Writes what [end] means for the job of [running], whose attempt
  /// started at [startedAt], now when it is `null`, then picks again.
  void _record({required RunningJob running, required AttemptEnd end, required DateTime? startedAt}) {
    final now = clock.now();
    tryWrite(
      action: 'record an attempt',
      write: () {
        store.dao.transaction(() {
          if (!store.holds(running.row.id)) {
            running.row.log.leaseLost(running.number);
            return;
          }
          _recorder.record(running: running, end: end, now: now, startedAt: startedAt ?? now);
        });
      },
    );
    _picks.scheduleAfterWork();
  }

  void _setWake() {
    _wake.cancel();
    if (_isDisposed) return;
    if (wake == null) {
      pushWakePlan();
    }
    if (_isPaused) return;
    final now = clock.now();
    final dueAt = store.dao.reads.nextDue(now);
    final foreignEnd = _foreignLeaseEnd?.add(const Duration(milliseconds: 1));
    final at = dueAt == null || (foreignEnd != null && foreignEnd.isBefore(dueAt)) ? foreignEnd : dueAt;
    if (at != null) {
      _wake.setTo(dueAt: at, now: now);
    }
  }
}
