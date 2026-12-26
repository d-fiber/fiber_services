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

import 'package:fiber_services/src/jobs/access/reading/jobs_observable.dart';
import 'package:fiber_services/src/jobs/access/reading/same_list.dart';
import 'package:fiber_services/src/jobs/model/job/job_info.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';
import 'package:fiber_services/src/jobs/storage/mapping/job_row_views.dart';
import 'package:meta/meta.dart';

/// The jobs in one [state], such as `Jobs.pending`, and how many there
/// are.
///
/// The queued jobs come in the order they would run, the running ones in
/// the order they were enqueued, and the finished ones the latest ended
/// first.
///
/// ```dart
/// for (final job in Jobs.failed.value) {
///   print('${job.name.value}: ${job.error?.kind.name}');
/// }
/// Jobs.pending.count.stream.listen(showBadge);
/// ```
final class JobGroup extends JobsObservable<List<JobInfo>> {
  /// The state of the jobs of this group.
  final JobState state;

  /// The jobs in [state].
  @internal
  JobGroup.internal(this.state)
    : super.internal(
        read: (store) => store.dao.reads.state(state).get().map((row) => row.info).toList(),
        same: sameList(),
      );

  /// How many jobs are in [state], cheaper than reading them to count.
  JobsObservable<int> get count => JobsObservable.internal(read: (store) => store.dao.reads.state(state).count());
}
