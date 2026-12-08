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

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
import 'package:fiber_services/src/core/jobs/store/columns/attempt_id.dart';
import 'package:fiber_services/src/core/jobs/store/table/job_row.dart';

/// One saved attempt of a job, deleted with its job, or by
/// `JobsDao.purge` once it started too long ago.
@Table(
  name: 'attempts',
  indexes: [
    Index(['job', 'number']),
  ],
)
final class AttemptRow {
  /// The id of the row, given when it was inserted.
  @PrimaryKey.rowId()
  final AttemptId id;

  /// The job of the attempt.
  @References(table: JobRow, onDelete: OnChange.cascade)
  final JobId job;

  /// Its place among the attempts of the job, from 1.
  final int number;

  /// When the attempt started.
  @Indexed()
  final DateTime startedAt;

  /// When the attempt ended.
  final DateTime? endedAt;

  /// How the attempt ended.
  final JobAttemptResult result;

  /// The runtime type of what the attempt threw.
  final String? errorType;

  /// What the attempt threw, or the reason it failed.
  final String? errorMessage;

  /// The row of the attempt [id].
  const AttemptRow({
    required this.id,
    required this.job,
    required this.number,
    required this.startedAt,
    required this.result,
    this.endedAt,
    this.errorType,
    this.errorMessage,
  });
}
