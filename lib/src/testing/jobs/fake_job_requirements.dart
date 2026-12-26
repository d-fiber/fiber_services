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

import 'package:fiber_services/src/jobs/definition/requirements/job_requirement_at_key.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';

/// Requirements a test meets and breaks by hand, to check how jobs wait
/// for a network or a charger.
///
/// ```dart
/// final requirements = FakeJobRequirements(met: []);
/// await startJobsForTest(registry: FiberServices.jobRegistry, requirements: requirements);
///
/// await Jobs.enqueue(task: const Ping()); // Ping requires the network.
/// requirements.set(requirement: JobRequirement.network, met: true);
/// await Jobs.idle;
/// ```
final class FakeJobRequirements implements JobRequirements {
  /// The requirements `Jobs.enqueue` refuses, as on a platform that cannot
  /// check them.
  final List<JobRequirement> unsupported;
  final Set<JobRequirement> _met;
  final Map<JobRequirement, List<MultiStreamController<bool>>> _listeners = {};

  /// Requirements of which [met] are met (every one when it is left out),
  /// and [unsupported] are refused, as on the web. A requirement listed
  /// twice counts once.
  ///
  /// ```dart
  /// final web = FakeJobRequirements(
  ///   unsupported: [JobRequirement.unmeteredNetwork, JobRequirement.charging],
  /// );
  /// ```
  FakeJobRequirements({List<JobRequirement>? met, this.unsupported = const []})
    : _met = {...met ?? JobRequirement.values};

  /// Whether [requirement] is met now.
  bool isMet(JobRequirement requirement) => _met.contains(requirement);

  /// Whether the queue follows [requirement] now, because a queued job
  /// needs it.
  bool isFollowed(JobRequirement requirement) => _listeners[requirement]?.isNotEmpty ?? false;

  /// Meets [requirement] when [isMet], breaks it otherwise, and tells the
  /// queue when that changes.
  void set({required JobRequirement requirement, required bool isMet}) {
    final isChanged = isMet ? _met.add(requirement) : _met.remove(requirement);
    if (!isChanged) return;
    for (final listener in [...?_listeners[requirement]]) {
      listener.add(isMet);
    }
  }

  @override
  bool supports(JobRequirement requirement) => !unsupported.contains(requirement);

  @override
  JobRequirementAtKey key(JobRequirement requirement) => JobRequirementAtKey.of(
    values: () => Stream<bool>.multi((controller) {
      final listeners = _listeners.putIfAbsent(requirement, () => [])..add(controller);
      controller
        ..add(isMet(requirement))
        ..onCancel = () => listeners.remove(controller);
    }),
  );
}
