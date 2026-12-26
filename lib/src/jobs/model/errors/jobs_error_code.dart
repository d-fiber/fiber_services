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

/// What went wrong in a `JobsException`, for an app that reacts to each
/// case:
///
/// ```dart
/// try {
///   await Jobs.retry(id);
/// } on JobsException catch (failure) {
///   if (failure.code != JobsErrorCode.notRetryable) {
///     rethrow;
///   }
/// }
/// ```
enum JobsErrorCode {
  /// The queue was used before `Jobs.initialize()` started it, or after
  /// `Jobs.dispose()`.
  notInitialized,

  /// An option is out of its bounds: a concurrency below 1, a retry policy
  /// without attempts or with a delay that is not positive, a timeout or an
  /// interval that is not positive, or a dependency on a periodic job.
  invalidOptions,

  /// The task enqueued has no `@Job` among the jobs the queue was started
  /// with, or two jobs share one name.
  unknownJob,

  /// No job has the id given to `Jobs.cancel`, `Jobs.retry` or the `after`
  /// of `Jobs.enqueue`.
  jobNotFound,

  /// The `after` of `Jobs.enqueue` makes a loop: a job would wait for a job
  /// that waits for it.
  cycle,

  /// `Jobs.retry` cannot queue the job again: another job queued or running
  /// holds its key.
  keyInUse,

  /// `Jobs.retry` was given a job that is not failed or cancelled, or one
  /// that waits for a job that failed or was cancelled.
  notRetryable,

  /// The job requires what this system does not report, such as
  /// `JobRequirement.charging` on the web.
  unsupportedRequirement,

  /// The saved jobs could not be opened, read or written.
  unavailable,

  /// `JobContext.service` was asked for a service the task cannot read:
  /// not the contract of the service of its file, a task that runs in the
  /// background, or the queue started without the services.
  serviceUnavailable,

  /// The app has background jobs, but the system cannot wake it for them:
  /// on iOS, the line of `AppDelegate` or the keys of `Info.plist` are
  /// missing. The message gives the lines to add. A debug build stops at
  /// `FiberServices.initialize()`; a release build logs it and runs the
  /// background jobs only while the app is open.
  backgroundNotConfigured,
}
