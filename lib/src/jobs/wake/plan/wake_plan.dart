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
import 'package:flutter/foundation.dart';

/// When the system should wake the app for the background jobs that need
/// the same [requires]: at [at] at the earliest, and at once, using the
/// quota of urgent work, when [isExpedited].
@internal
@immutable
final class JobWake {
  /// What the device must offer for the jobs of this wake.
  final List<JobRequirement> requires;

  /// The earliest time one of them is due.
  final DateTime at;

  /// Whether a job of `JobPriority.high` is due now among them.
  final bool isExpedited;

  /// A wake at [at] for the jobs that need [requires], expedited when
  /// [isExpedited].
  const JobWake({required this.requires, required this.at, required this.isExpedited});

  /// [requires] as the mask the system side reads.
  int get mask => requires.fold(0, (mask, requirement) => mask | requirement.bit);

  /// This wake as the system side reads it.
  Map<String, Object> toMessage() => {'mask': mask, 'at': at.millisecondsSinceEpoch, 'isExpedited': isExpedited};

  @override
  bool operator ==(Object other) =>
      other is JobWake && other.mask == mask && other.at.isAtSameMomentAs(at) && other.isExpedited == isExpedited;

  @override
  int get hashCode => Object.hash(mask, at.millisecondsSinceEpoch, isExpedited);

  @override
  String toString() =>
      'JobWake(${requires.map((requirement) => requirement.name).join('+')} at $at'
      '${isExpedited ? ', expedited' : ''})';
}

/// The wakes the system should keep for the background jobs queued now,
/// one per set of requirements, empty when no background job waits.
@internal
@immutable
final class WakePlan {
  /// The wakes, in the order of their masks.
  final List<JobWake> wakes;

  /// A plan of [wakes].
  const WakePlan(this.wakes);

  /// A plan without any wake.
  static const WakePlan empty = WakePlan([]);

  /// This plan as the system side reads it.
  Map<String, Object> toMessage() => {
    'wakes': [for (final wake in wakes) wake.toMessage()],
  };

  @override
  bool operator ==(Object other) => other is WakePlan && listEquals(other.wakes, wakes);

  @override
  int get hashCode => Object.hashAll(wakes);

  @override
  String toString() => 'WakePlan($wakes)';
}
