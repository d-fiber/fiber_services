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

import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_services/src/jobs/models/attempt/job_error.dart';
import 'package:fiber_services/src/jobs/models/identity/job_id.dart';
import 'package:fiber_services/src/jobs/models/identity/job_name.dart';
import 'package:meta/meta.dart';

/// What the queue logs about one job, under [tag]: its name and id, never
/// its parameters, which may name a person.
///
/// ```dart
/// JobLog(name: const JobName('upload_photo'), id: const JobId(42)).started(1);
/// // upload_photo #42: attempt 1 started.
/// ```
@internal
final class JobLog {
  /// The tag of every entry of the queue.
  static const LogTag tag = LogTag('jobs');

  /// The kind of the job.
  final JobName name;

  /// The id of the job.
  final JobId id;

  /// The log of the job [id], of the kind [name].
  const JobLog({required this.name, required this.id});

  String get _label => '${name.value} #${id.value}';

  /// Writes that the queue could not [action], because of [failure] thrown
  /// at [stackTrace].
  static void unavailable({required String action, required Object failure, required StackTrace stackTrace}) =>
      Logan.error(message: 'The jobs could not $action.', error: failure, stackTrace: stackTrace, tag: tag);

  /// Writes that the job was enqueued.
  void enqueued() => Logan.debug(message: '$_label queued.', tag: tag);

  /// Writes that its [attempt]th attempt started.
  void started(int attempt) => Logan.debug(message: '$_label: attempt $attempt started.', tag: tag);

  /// Writes that its [attempt]th attempt ended the job, after [elapsed].
  void done({required int attempt, required Duration elapsed}) =>
      Logan.info(message: '$_label: attempt $attempt done in ${elapsed.inMilliseconds} ms.', tag: tag);

  /// Writes that its [attempt]th attempt failed with [error], what it
  /// [thrown] at [stackTrace] attached, and that the job runs again after
  /// [delay].
  void retried({
    required int attempt,
    required JobError error,
    required Duration delay,
    Object? thrown,
    StackTrace? stackTrace,
  }) => Logan.warning(
    message:
        '$_label: attempt $attempt ended with ${error.kind.name}, '
        'next attempt in ${delay.inSeconds} s.',
    error: thrown,
    stackTrace: stackTrace,
    tag: tag,
  );

  /// Writes that the job failed for good with [error], what its last
  /// attempt [thrown] at [stackTrace] attached.
  void failed({required JobError error, Object? thrown, StackTrace? stackTrace}) => Logan.error(
    message: '$_label failed for good: ${error.kind.name}.',
    error: thrown,
    stackTrace: stackTrace,
    tag: tag,
  );

  /// Writes that another engine took the job over while its [attempt]th
  /// attempt ran here, so that what it answers is dropped.
  void leaseLost(int attempt) => Logan.warning(
    message: '$_label: attempt $attempt was taken over by another engine; its answer is dropped.',
    tag: tag,
  );

  /// Writes that the job was cancelled, and the [waiting] jobs with it.
  void cancelled(int waiting) => Logan.info(
    message:
        '$_label cancelled'
        '${waiting == 0 ? '' : ', with $waiting jobs waiting for it'}.',
    tag: tag,
  );
}
