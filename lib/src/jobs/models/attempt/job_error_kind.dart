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

/// Why an attempt of a job did not end with `JobOutcome.done()`, or why the
/// job could not run at all.
enum JobErrorKind {
  /// The task threw: the error keeps the type and the message of what it
  /// threw.
  thrown,

  /// The task answered `JobOutcome.fail(reason)`: the error keeps the
  /// reason as its message.
  failed,

  /// The task answered `JobOutcome.retry()`.
  retried,

  /// The attempt ran longer than its timeout, from `JobTask.timeout` or
  /// `JobsOptions.timeout`.
  timedOut,

  /// A background task crashed, for example out of memory. The job
  /// is tried again, as after an error.
  crashed,

  /// The app stopped while the attempt ran, killed by the system or
  /// closed by the user, and the next launch found the job still running.
  interrupted,

  /// A job this job waited for failed or was cancelled, so this job was
  /// cancelled: the message names that job.
  dependencyFailed,

  /// No `@Job` of the app had the name of the job, as after a job was
  /// renamed or removed. Since fiber_services 4.0.1 such a job waits
  /// instead, so only a job that failed before keeps this kind.
  unknownJob,

  /// The saved parameters of the job no longer fit its task, as after a
  /// field changed its type.
  undecodable,
}
