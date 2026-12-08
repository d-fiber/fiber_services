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

import 'package:fiber_services/src/core/jobs/host/attempt_order.dart';
import 'package:fiber_services/src/core/jobs/host/attempt_run.dart';
import 'package:flutter/foundation.dart';

/// Where the engine runs attempts: the main isolate, or the pool of worker
/// isolates of the `@Job.background` tasks.
@internal
abstract interface class AttemptHost {
  /// How many more attempts it can start now.
  int get room;

  /// Starts [order], whose progress goes to [onProgress].
  AttemptRun launch({
    required AttemptOrder order,
    required ValueChanged<double> onProgress,
  });

  /// Stops what it keeps while no attempt of it runs: the engine calls it
  /// once none is running nor ready.
  void release();

  /// Stops every attempt and everything it keeps, completing once they
  /// are stopped.
  Future<void> dispose();
}
