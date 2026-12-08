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

import 'dart:math';

import 'package:fiber_logan/testing.dart';
import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';
import 'package:sqlite3/sqlite3.dart';

import 'tasks/jobs.g.dart';
import 'tasks/scripts.dart';

/// The queue of a test, started on the tasks of the tests with a clock
/// moved by hand and requirements met by hand, disposed at the end of the
/// test.
final class JobsBed {
  /// The clock of the queue.
  final JobsTestClock clock;

  /// The requirements of the queue.
  final FakeJobRequirements requirements;

  JobsBed._({required this.clock, required this.requirements});

  /// Starts `Logan` quietly and the queue of [registry] with [options], on
  /// [database] or a new database in memory, paused when [paused], with
  /// [requirements], every one met by default, and the jitter of [seed].
  static Future<JobsBed> start({
    JobRegistry registry = TestJobs.registry,
    JobsOptions options = const JobsOptions(timeout: null),
    FakeJobRequirements? requirements,
    CommonDatabase? database,
    JobsTestClock? clock,
    bool paused = false,
    int seed = 7,
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bed = JobsBed._(
      clock: clock ?? JobsTestClock(),
      requirements: requirements ?? FakeJobRequirements(),
    );
    addTearDown(() async {
      await Jobs.dispose();
      await Logan.dispose();
      Scripts.reset();
    });
    final shared = database ?? sqlite3.openInMemory();
    await startLoganForTest(database: shared);
    await startJobsForTest(
      registry: registry,
      options: options,
      database: shared,
      clock: bed.clock,
      requirements: bed.requirements,
      random: Random(seed),
      paused: paused,
    );
    return bed;
  }

  /// Moves the clock [by] that long, then waits for the queue to settle.
  Future<void> advance(Duration by) async {
    clock.advance(by);
    await Jobs.idle;
  }
}
