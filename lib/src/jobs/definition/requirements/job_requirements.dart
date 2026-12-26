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

import 'package:fiber_services/src/jobs/definition/requirements/job_requirement_at_key.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';

/// Where the queue learns whether the requirements of its jobs are met: is
/// the device online, on an unmetered network, on its charger.
///
/// The queue does not read the device itself, so that it runs on any
/// platform and in a test without native code. `FiberServices.initialize()`
/// gives it the device the app runs on. An app without `fiber_services`
/// gives its own, or [JobRequirements.none] when no job requires anything,
/// and a test gives `FakeJobRequirements` of
/// `package:fiber_services/testing.dart`.
///
/// The queue asks [supports] when a job is enqueued, and listens to the
/// stream of [key] only while a queued job needs that requirement, to spare
/// the battery.
///
/// ```dart
/// final class ConnectivityRequirements implements JobRequirements {
///   @override
///   bool supports(JobRequirement requirement) =>
///       requirement == JobRequirement.network;
///
///   @override
///   JobRequirementAtKey key(JobRequirement requirement) =>
///       JobRequirementAtKey.of(values: () => Connectivity().onConnectivityChanged.map(isConnected));
/// }
///
/// await Jobs.initialize(
///   registry: FiberServices.jobRegistry,
///   requirements: ConnectivityRequirements(),
/// );
/// ```
abstract interface class JobRequirements {
  /// Requirements this platform cannot check: a job that requires one is
  /// refused by `Jobs.enqueue` with `JobsErrorCode.unsupportedRequirement`,
  /// rather than left waiting forever.
  const factory JobRequirements.none() = _NoJobRequirements;

  /// Whether [requirement] can be followed on this system.
  ///
  /// A job that requires one this returns `false` for is refused when it is
  /// enqueued.
  bool supports(JobRequirement requirement);

  /// The state of [requirement], whose stream says whether it is met.
  ///
  /// Called only for a requirement [supports] accepts.
  JobRequirementAtKey key(JobRequirement requirement);
}

final class _NoJobRequirements implements JobRequirements {
  const _NoJobRequirements();

  @override
  bool supports(JobRequirement requirement) => false;

  @override
  JobRequirementAtKey key(JobRequirement requirement) =>
      JobRequirementAtKey.of(values: () => Stream<bool>.value(false));
}
