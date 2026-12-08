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

import 'package:fiber_services/src/core/jobs/engine/attempts/running_job.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_host.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
import 'package:meta/meta.dart';

/// The attempts the engine started and has not settled yet, one per job,
/// and those that timed out while their task runs on.
///
/// A job whose timed-out task still runs does not start again before that
/// task returned, so that two attempts of one job never run together.
@internal
final class RunningJobs {
  final Map<JobId, RunningJob> _current = {};
  final Map<JobId, RunningJob> _abandoned = {};

  /// How many attempts run and count against the concurrency.
  int get count => _current.length;

  /// How many attempts were given up on while their task runs on.
  int get abandonedCount => _abandoned.length;

  /// The attempts that run and count.
  Iterable<RunningJob> get current => _current.values;

  /// The attempts given up on.
  Iterable<RunningJob> get abandoned => _abandoned.values;

  /// The attempt of the job [id] that runs now, `null` when none does.
  RunningJob? of(JobId id) => _current[id];

  /// Whether [running] is still the attempt of its job.
  bool isCurrent(RunningJob running) =>
      identical(_current[running.row.id], running);

  /// Whether the job [id] has an attempt given up on that still runs.
  bool isAbandoned(JobId id) => _abandoned.containsKey(id);

  /// Whether an attempt runs on [host].
  bool anyOn(AttemptHost host) =>
      _current.values.any((running) => running.host == host);

  /// Records that [running] started.
  void add(RunningJob running) => _current[running.row.id] = running;

  /// Records that [running] ended.
  void remove(RunningJob running) => _current.remove(running.row.id);

  /// Records that [running] timed out while its task runs on.
  void abandon(RunningJob running) => _abandoned[running.row.id] = running;

  /// Forgets [running] once its task returned, and answers whether it was
  /// an attempt given up on.
  bool release(RunningJob running) {
    final id = running.row.id;
    if (!identical(_abandoned[id], running)) return false;
    _abandoned.remove(id);
    return true;
  }

  /// Forgets every attempt.
  void clear() {
    _current.clear();
    _abandoned.clear();
  }
}
