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

import 'package:fiber_observable/observable.dart';
import 'package:fiber_services/src/core/jobs/engine/current_engine.dart';
import 'package:fiber_services/src/core/jobs/exception/jobs_exception.dart';
import 'package:fiber_services/src/core/jobs/read/feed/read_changes.dart';
import 'package:fiber_services/src/core/jobs/store/job_store.dart';
import 'package:meta/meta.dart';

/// A value read from the jobs, such as `Jobs.pending.count`, that a screen
/// can show and follow as the jobs change.
///
/// [value] gives it now, and [stream] gives it and then each new value. A
/// screen builds its first state from [value] and follows [stream]:
///
/// ```dart
/// final failed = Jobs.failed.value;
/// Jobs.pending.count.stream.listen((count) => print('$count jobs to run'));
/// ```
///
/// Its failures are a [JobsException]: of code
/// `JobsErrorCode.notInitialized` when the queue is not started, and
/// `unavailable` when the jobs cannot be read. [value] throws it; [stream]
/// adds it as an error, and ends when the queue is not started or stops.
base class JobsObservable<T> extends ComputedObservable<T> {
  /// The value [read] gives from the store of the queue, a new one given
  /// only when [same] (`==` by default) says it differs.
  @internal
  JobsObservable.internal({
    required T Function(JobStore store) read,
    ObservableEquality<T>? same,
  }) : super(read: () => _readAsJobs(read), changes: readChanges, same: same);

  /// What [read] gives from the store of the current engine, its failures
  /// thrown as a [JobsException].
  static T _readAsJobs<T>(T Function(JobStore store) read) {
    final store = CurrentEngine.require().store;
    try {
      return read(store);
    } on Object catch (failure, stackTrace) {
      throw JobsException.of(
        failure: failure,
        stackTrace: stackTrace,
        action: 'be read',
      );
    }
  }
}
