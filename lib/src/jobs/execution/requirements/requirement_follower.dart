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

import 'dart:async';

import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:flutter/foundation.dart';

/// Whether each requirement the queued jobs need is met, followed on
/// [source] only while a queued job needs it.
@internal
final class RequirementFollower {
  /// Where the requirements are read.
  final JobRequirements source;

  /// What runs when a requirement changes.
  final VoidCallback onChange;
  final Map<JobRequirement, StreamSubscription<bool>> _followed = {};
  final List<JobRequirement> _met = [];

  /// A follower of [source] that calls [onChange] when a requirement becomes
  /// met or not.
  RequirementFollower({required this.source, required this.onChange});

  /// The requirements followed now.
  List<JobRequirement> get followed => [..._followed.keys];

  /// The mask of the requirements not met now, the ones not followed
  /// included.
  int get unmetMask => JobRequirement.values
      .where((requirement) => !_met.contains(requirement))
      .fold(0, (mask, requirement) => mask | requirement.bit);

  /// Follows each of [requirements] not followed yet.
  void follow(Iterable<JobRequirement> requirements) {
    for (final requirement in requirements) {
      _followed[requirement] ??= source
          .key(requirement)
          .stream()
          .listen((isMet) => _changed(requirement: requirement, isMet: isMet));
    }
  }

  /// Stops following each requirement that [isNeeded] says no queued job
  /// needs anymore.
  void release(bool Function(JobRequirement requirement) isNeeded) {
    for (final requirement in [..._followed.keys]) {
      if (isNeeded(requirement)) continue;
      if (_followed.remove(requirement) case final subscription?) {
        unawaited(subscription.cancel());
      }
      _met.remove(requirement);
    }
  }

  /// Stops following every requirement.
  void dispose() {
    for (final subscription in _followed.values) {
      unawaited(subscription.cancel());
    }
    _followed.clear();
    _met.clear();
  }

  void _changed({required JobRequirement requirement, required bool isMet}) {
    final isChanged = isMet ? !_met.contains(requirement) : _met.contains(requirement);
    if (isMet && isChanged) {
      _met.add(requirement);
    } else if (isChanged) {
      _met.remove(requirement);
    }
    if (isChanged) {
      onChange();
    }
  }
}
