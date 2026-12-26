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
import 'package:flutter/services.dart';

import 'path_plugin.dart';

part '../../../gen/jobs/support/jobs/tasks/background_tasks.g.dart';

/// What a [ProbeTask] does in its worker.
enum Probe {
  /// Fails with the name of its isolate.
  isolateName,

  /// Reports half of its progress, then waits to be cancelled.
  progressUntilCancelled,

  /// Keeps the processor busy and never returns.
  spinForever,

  /// Throws an error it does not catch, which stops its isolate.
  crash,

  /// Kills its isolate without an error.
  exit,

  /// Fails with the folder the path plugin gives, and the messenger of
  /// its isolate.
  plugin,
}

/// A background task that tells the test what its worker sees, through
/// the reason it fails with.
@Job(name: 'probe', isBackground: true)
final class ProbeTask extends JobTask {
  /// What it does.
  final Probe probe;

  /// Its timeout.
  final Duration? limit;

  /// A task that does [probe], stopped after [limit] when given.
  const ProbeTask({required this.probe, this.limit});

  /// A probe runs once, so that the test reads its only attempt.
  @override
  RetryPolicy get retry => const RetryPolicy.none();

  @override
  Duration? get timeout => limit;

  @override
  Future<JobOutcome> run(JobContext context) async {
    switch (probe) {
      case Probe.isolateName:
        return JobOutcome.fail(Isolate.current.debugName ?? '');
      case Probe.progressUntilCancelled:
        context.progress(0.5);
        await context.cancelled;
        return const JobOutcome.retry();
      case Probe.spinForever:
        for (;;) {}
      case Probe.crash:
        scheduleMicrotask(() => throw StateError('The worker broke.'));
        await Completer<void>().future;
        return const JobOutcome.done();
      case Probe.exit:
        Isolate.current.kill();
        await Completer<void>().future;
        return const JobOutcome.done();
      case Probe.plugin:
        final folder = await PathPlugin.instance.temporaryDirectory();
        final messenger = BackgroundIsolateBinaryMessenger.instance;
        return JobOutcome.fail('$folder ${messenger.runtimeType}');
    }
  }
}

/// Whether the isolate that reads it is the one of the test: `true` once
/// [markTestIsolate] ran there, `false` in a worker, which has its own
/// copy of every global.
bool _isTestIsolate = false;

/// Marks the isolate of the test, so that a [BackgroundSpinTask] that runs
/// there fails instead of passing.
void markTestIsolate() => _isTestIsolate = true;

/// Keeps the processor busy for [spin] in a worker isolate, and fails when
/// it runs on the isolate of the test.
@Job(name: 'background_spin', isBackground: true)
final class BackgroundSpinTask extends JobTask {
  /// How long it keeps the processor busy.
  final Duration spin;

  /// A task busy for [spin].
  const BackgroundSpinTask(this.spin);

  @override
  Future<JobOutcome> run(JobContext context) async {
    if (_isTestIsolate) return const JobOutcome.fail('Ran on the isolate of the test.');
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsed < spin) {}
    return const JobOutcome.done();
  }
}
