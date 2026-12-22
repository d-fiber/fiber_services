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

import 'package:fiber_services/src/jobs/models/job/job_requirement.dart';
import 'package:fiber_services/src/jobs/wake/plan/wake_diagnostics.dart';
import 'package:meta/meta.dart';

/// A run of the background jobs the system started: what it allows, and
/// until when.
@internal
@immutable
final class SystemWake {
  /// The id the system side gave it.
  final String id;

  /// When the system ends it.
  final DateTime deadline;

  /// After when no new attempt starts, so that the ones started can end
  /// before [deadline].
  final DateTime startUntil;

  /// What the device offered when the wake started.
  final List<JobRequirement> met;

  /// What the app asked of its logs, its timings and its crashes.
  final WakeDiagnostics diagnostics;

  /// The wake [id], which may start attempts until [startUntil] and ends
  /// at [deadline], on a device that offers [met].
  const SystemWake({
    required this.id,
    required this.deadline,
    required this.startUntil,
    required this.met,
    this.diagnostics = const WakeDiagnostics(),
  });

  /// The wake the system side described in [message].
  factory SystemWake.fromMessage(Map<Object?, Object?> message) {
    final mask = message['met']! as int;
    return SystemWake(
      id: message['id']! as String,
      deadline: DateTime.fromMillisecondsSinceEpoch(message['deadline']! as int, isUtc: true),
      startUntil: DateTime.fromMillisecondsSinceEpoch(message['startUntil']! as int, isUtc: true),
      met: [
        for (final requirement in JobRequirement.values)
          if (mask & requirement.bit != 0) requirement,
      ],
      diagnostics: WakeDiagnostics.fromMessage(message['diagnostics'] as String?),
    );
  }
}
