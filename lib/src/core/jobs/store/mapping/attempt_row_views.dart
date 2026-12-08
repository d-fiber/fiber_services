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

import 'package:fiber_services/src/core/jobs/model/attempt/job_attempt.dart';
import 'package:fiber_services/src/core/jobs/model/attempt/job_attempt_result.dart';
import 'package:fiber_services/src/core/jobs/model/attempt/job_error.dart';
import 'package:fiber_services/src/core/jobs/model/attempt/job_error_kind.dart';
import 'package:fiber_services/src/core/jobs/store/table/attempt_row.dart';
import 'package:meta/meta.dart';

/// A row of the table of the attempts as the reads give it.
@internal
extension AttemptRowViewsExtension on AttemptRow {
  /// This row as the attempt the reads give, with the error its result
  /// keeps: the type and the message of what was thrown, the message of a
  /// failure or a crash, and the kind alone for the other setbacks.
  JobAttempt get info => JobAttempt(
    number: number,
    startedAt: startedAt,
    endedAt: endedAt,
    result: result,
    error: switch (result) {
      JobAttemptResult.thrown => JobError(
        kind: JobErrorKind.thrown,
        type: errorType,
        message: errorMessage,
      ),
      JobAttemptResult.failed => JobError(
        kind: JobErrorKind.failed,
        message: errorMessage,
      ),
      JobAttemptResult.crashed => JobError(
        kind: JobErrorKind.crashed,
        message: errorMessage,
      ),
      JobAttemptResult.retried => const JobError(kind: JobErrorKind.retried),
      JobAttemptResult.timedOut => const JobError(kind: JobErrorKind.timedOut),
      JobAttemptResult.interrupted => const JobError(
        kind: JobErrorKind.interrupted,
      ),
      JobAttemptResult.running ||
      JobAttemptResult.done ||
      JobAttemptResult.cancelled => null,
    },
  );
}
