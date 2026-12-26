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

import 'package:fiber_services/src/device/daemon.dart';
import 'package:fiber_services/src/device/model/power/battery_state.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirement_at_key.dart';
import 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
import 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
import 'package:flutter/foundation.dart';

/// The requirements of the jobs as the device reports them, which
/// `FiberServices.initialize()` gives the queue.
///
/// The queue owns no access to the device: fiber_services, the only package
/// that reads [Daemon], hands it this. It is listened to only while a
/// queued job needs a requirement, to spare the battery. Only
/// [JobRequirement.network] is supported on the web.
///
/// ```dart
/// await Jobs.initializePaused(
///   registry: registry,
///   options: options,
///   requirements: const DaemonJobRequirements.platform(),
/// );
/// ```
@internal
final class DaemonJobRequirements implements JobRequirements {
  final Daemon? _daemon;

  /// Whether the app runs in a browser.
  final bool isWeb;

  /// The requirements of [daemon], `Daemon.instance` when it is `null`,
  /// on the web when [isWeb].
  const DaemonJobRequirements({required this.isWeb, this._daemon});

  /// The requirements of `Daemon.instance`, on the platform the app runs on.
  const DaemonJobRequirements.platform() : this(isWeb: kIsWeb);

  /// The device the requirements are read from, created on the first
  /// requirement followed rather than when the queue starts.
  Daemon get daemon => _daemon ?? Daemon.instance;

  @override
  bool supports(JobRequirement requirement) => !isWeb || requirement == JobRequirement.network;

  @override
  JobRequirementAtKey key(JobRequirement requirement) => JobRequirementAtKey.of(values: () => _met(requirement));

  Stream<bool> _met(JobRequirement requirement) => switch (requirement) {
    JobRequirement.network => daemon.network.stream.map((network) => network.isOnline),
    JobRequirement.unmeteredNetwork => daemon.network.stream.map(
      (network) => network.isOnline && network.isMetered == false,
    ),
    JobRequirement.charging => daemon.battery.stream.map(
      (battery) => battery.isPluggedIn || battery.state == BatteryState.noBattery,
    ),
    JobRequirement.batteryNotLow => daemon.battery.stream.map((battery) => !battery.isLow && !battery.isPowerSaving),
    JobRequirement.storageNotLow => daemon.storage.stream.map((storage) => !storage.isLow),
  };
}
