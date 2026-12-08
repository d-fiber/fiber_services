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

import 'dart:isolate';
import 'dart:ui';

import 'package:fiber_services/src/core/jobs/host/attempt_host.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_order.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_run.dart';
import 'package:fiber_services/src/core/jobs/host/worker/job_worker.dart';
import 'package:fiber_services/src/core/jobs/options/job_workers.dart';
import 'package:fiber_services/src/core/jobs/registry/job_registry.dart';
import 'package:flutter/foundation.dart';

/// The worker isolates of the `@Job.background` tasks: up to [size] of
/// them, each running one task at a time.
///
/// Workers start on demand and stop once no background task is left, so
/// that an app without one never starts a worker and a test leaves none
/// behind.
@internal
final class WorkerPool implements AttemptHost {
  /// How many workers run at most.
  final int size;

  /// The kinds of jobs the workers build back.
  final JobRegistry registry;

  /// What each worker runs before its first task.
  final JobWorkerSetup? setup;

  /// The token of the root isolate, for the plugins.
  final RootIsolateToken? token;
  final List<JobWorker> _workers = [];
  int _spawned = 0;
  bool _isDisposed = false;

  /// A pool of up to [size] workers, which build their tasks with
  /// [registry] after [setup] and reach the plugins with [token].
  WorkerPool({
    required this.size,
    required this.registry,
    required this.setup,
    required this.token,
  });

  /// The isolates of the workers, those already spawned.
  @visibleForTesting
  List<Isolate> get isolates => [
    for (final worker in _workers)
      if (worker.isolate case final isolate?) isolate,
  ];

  /// How many workers are alive.
  @visibleForTesting
  int get count => _workers.length;

  @override
  int get room =>
      _isDisposed ? 0 : size - _workers.where((worker) => worker.isBusy).length;

  @override
  AttemptRun launch({
    required AttemptOrder order,
    required ValueChanged<double> onProgress,
  }) {
    final worker =
        _workers.where((worker) => !worker.isBusy).firstOrNull ?? _spawn();
    return worker.run(order: order, onProgress: onProgress);
  }

  @override
  void release() {
    final idle = _workers.where((worker) => !worker.isBusy).toList();
    for (final worker in idle) {
      _workers.remove(worker);
      worker.stop().ignore();
    }
  }

  @override
  Future<void> dispose() async {
    _isDisposed = true;
    final workers = [..._workers];
    _workers.clear();
    await Future.wait([for (final worker in workers) worker.stop()]);
  }

  JobWorker _spawn() {
    final worker = JobWorker(
      name: 'jobs worker ${++_spawned}',
      registry: registry,
      setup: setup,
      token: token,
      onExit: _workers.remove,
    );
    _workers.add(worker);
    return worker;
  }
}
