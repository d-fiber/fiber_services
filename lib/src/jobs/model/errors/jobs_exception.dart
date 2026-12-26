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

import 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
import 'package:meta/meta.dart';

/// Why a call of `Jobs` or of the `jobs` of a service failed: the only
/// exception the queue throws.
///
/// [code] tells the case to react to, [message] says what happened and
/// what to do, and [cause] keeps the original error, to diagnose it.
///
/// ```dart
/// try {
///   await jobs.photos.backupPhotos.add(const BackupPhotos());
/// } on JobsException catch (failure) {
///   if (failure.code == JobsErrorCode.unsupportedRequirement) {
///     showBackupNeedsTheApp();
///   }
/// }
/// ```
final class JobsException implements Exception {
  /// What went wrong.
  final JobsErrorCode code;

  /// What happened, and what to do about it.
  final String message;

  /// The original error, `null` for a mistake in the use of the queue.
  final Object? cause;

  /// Where [cause] was thrown, `null` without a [cause].
  final StackTrace? causeStackTrace;

  /// An exception of [code], explained by [message], caused by [cause].
  @internal
  const JobsException({required this.code, required this.message, this.cause, this.causeStackTrace});

  /// The exception of a call before `Jobs.initialize()` or after
  /// `Jobs.dispose()`.
  @internal
  const JobsException.notInitialized()
    : this(
        code: JobsErrorCode.notInitialized,
        message:
            'The jobs are not started: await FiberServices.initialize(), or '
            'Jobs.initialize(), in main before runApp.',
      );

  /// [failure] as a [JobsException]: itself when it is one, otherwise one
  /// of code `JobsErrorCode.unavailable` saying the jobs could not
  /// [action].
  ///
  /// ```dart
  /// JobsException.of(failure: error, stackTrace: trace, action: 'be read');
  /// // JobsException(unavailable): The jobs could not be read on this device.
  /// ```
  @internal
  factory JobsException.of({required Object failure, required StackTrace stackTrace, required String action}) =>
      switch (failure) {
        final JobsException exception => exception,
        _ => JobsException(
          code: JobsErrorCode.unavailable,
          message: 'The jobs could not $action on this device.',
          cause: failure,
          causeStackTrace: stackTrace,
        ),
      };

  @override
  String toString() => 'JobsException(${code.name}): $message';
}
