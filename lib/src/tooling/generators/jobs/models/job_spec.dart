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

import 'package:fiber_services/src/tooling/generators/jobs/models/param_spec.dart';

/// What the part of a file needs to know of one of its `@Job` classes.
final class JobSpec {
  /// The name of the task class.
  final String className;

  /// The name of `@Job`.
  final String name;

  /// Whether its attempts run in the background.
  final bool isBackground;

  /// Whether the class overrides `JobTask.every`, so that the queue
  /// builds its task on its own at each start.
  final bool isPeriodic;

  /// The prefix the file names `JobType`, `JobName` and `JobParams` with,
  /// such as `jobs.`, or empty.
  final String ownPrefix;

  /// The parameters of its constructor, in their order.
  final List<ParamSpec> params;

  /// The contract of the service of its file, as the file names it, `null`
  /// for a file without a service.
  final String? serviceType;

  /// The names of `@Job(previousNames:)`, which the queue reads as [name].
  final List<String> previousNames;

  /// The class [className], stored under [name], run in the background when
  /// [isBackground], scheduled at each start when [isPeriodic], whose
  /// constructor takes [params], whose file names the types of
  /// `fiber_services` with [ownPrefix] and declares the service
  /// [serviceType].
  const JobSpec({
    required this.className,
    required this.name,
    required this.isBackground,
    required this.isPeriodic,
    required this.ownPrefix,
    required this.params,
    required this.serviceType,
    this.previousNames = const [],
  });

  /// The name of the `JobType` the part declares for it, which the registry
  /// lists: `uploadBackupJobType` for `UploadBackup`.
  String get typeName => jobTypeNameOf(className);

  /// The name of its member under `jobs`: `uploadBackup` for
  /// `UploadBackup`.
  String get memberName => jobMemberNameOf(className);
}

/// The name of the member of the task class [className] under the
/// `jobs` of a service: `uploadBackup` for `UploadBackup`.
String jobMemberNameOf(String className) =>
    className.isEmpty ? className : '${className[0].toLowerCase()}${className.substring(1)}';

/// The name of the `JobType` of the task class [className]:
/// `uploadBackupJobType` for `UploadBackup`.
String jobTypeNameOf(String className) =>
    className.isEmpty ? 'jobType' : '${className[0].toLowerCase()}${className.substring(1)}JobType';
