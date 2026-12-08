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

import 'package:fiber_services/fiber_services.dart';

/// A job that counts to [target], one step at a time, fails its first
/// attempt when [failsOnce], to show a retry, and is kept unique when
/// [isUnique], to show a key.
@Job('count')
final class CountJob extends JobTask {
  /// The number it counts to.
  final int target;

  /// Whether its first attempt throws.
  final bool failsOnce;

  /// Whether a second job counting to [target] joins the first one while
  /// it is queued or running.
  final bool isUnique;

  /// A job counting to [target].
  const CountJob({
    required this.target,
    this.failsOnce = false,
    this.isUnique = false,
  });

  @override
  JobKey? get unique => isUnique ? JobKey('count:$target') : null;

  @override
  RetryPolicy? get retry => failsOnce
      ? const RetryPolicy.exponential(first: Duration(seconds: 2))
      : null;

  @override
  Future<JobOutcome> run(JobContext context) async {
    if (failsOnce && context.attempt == 1) {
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
