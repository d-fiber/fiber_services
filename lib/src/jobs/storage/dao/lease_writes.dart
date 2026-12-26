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

import 'package:fiber_services/gen/database/jobs.tables.g.dart';
import 'package:fiber_services/src/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/jobs/model/job/job_state.dart';

/// The leases of the running jobs: which engine runs a job, and until
/// when, so that another engine takes over a job whose engine died.
///
/// ```dart
/// final isMine = dao.leases.renew(id: id, owner: owner, until: until);
/// ```
final class LeaseWrites {
  final JobsTables _tables;

  /// The leases kept in [_tables].
  LeaseWrites(this._tables);

  /// Pushes the lease of the running job [id] held by [owner] back to
  /// [until], and answers whether [owner] still held it.
  bool renew({required JobId id, required String owner, required DateTime until}) =>
      _tables.jobs
          .where(
            (o) => o.id.eq(id)
              ..leaseOwner.eq(owner)
              ..state.eq(JobState.running),
          )
          .update((o) => o.leaseUntil(until))
          .orThrow() ==
      1;

  /// Whether [owner] holds the lease of the running job [id].
  bool isLeasedTo({required JobId id, required String owner}) =>
      _tables.jobs
          .where(
            (o) => o.id.eq(id)
              ..leaseOwner.eq(owner)
              ..state.eq(JobState.running),
          )
          .count() ==
      1;
}
