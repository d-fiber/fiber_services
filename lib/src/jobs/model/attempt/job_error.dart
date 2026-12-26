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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:fiber_services/src/jobs/model/attempt/job_error_kind.dart';
import 'package:meta/meta.dart';

/// What went wrong in the last attempt of a job, to show or report it.
///
/// It keeps the type and the message of what the task threw, or the reason
/// it gave, never the parameters of the task. A message saved here should
/// say what failed, not whom it was about.
@immutable
final class JobError with Parity {
  /// Why the attempt did not end with `JobOutcome.done()`.
  final JobErrorKind kind;

  /// The runtime type of what the task threw, such as `SocketException`,
  /// `null` unless [kind] is [JobErrorKind.thrown].
  final String? type;

  /// What the task threw, as its `toString()`, or the reason it gave to
  /// `JobOutcome.fail`, `null` when there is nothing to tell.
  final String? message;

  /// An error of [kind], with the [type] and the [message] of what was
  /// thrown when there is one.
  const JobError({required this.kind, this.type, this.message});

  @override
  void props(ParityProps props) => props
    ..value(name: 'kind', value: kind)
    ..value(name: 'type', value: type)
    ..value(name: 'message', value: message);

  @override
  String toString() => 'JobError(${kind.name}, $type: $message)';
}
