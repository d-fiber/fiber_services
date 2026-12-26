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

import 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
import 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
import 'package:fiber_services/src/jobs/definition/task/job_context.dart';
import 'package:fiber_services/src/jobs/execution/attempt/attempt_host.dart';
import 'package:fiber_services/src/jobs/execution/hosts/background_host.dart'
    if (dart.library.js_interop) 'package:fiber_services/src/jobs/execution/hosts/background_host_web.dart';
import 'package:fiber_services/src/jobs/execution/hosts/main/main_host.dart';
import 'package:meta/meta.dart';

/// The two places the attempts run: the main isolate, and the host of the
/// background tasks, `@Job(name: 'name', isBackground: true)`.
@internal
final class AttemptHosts {
  /// Where the `@Job` tasks run.
  final AttemptHost main;

  /// Where the background tasks run: a pool of worker isolates, or
  /// the main isolate on the web and with `JobWorkers.none()`.
  final AttemptHost background;

  /// The hosts of the tasks of [registry], sized by [options], the tasks
  /// of the main isolate reading their service through [services].
  AttemptHosts({required JobRegistry registry, required JobsOptions options, JobServiceLookup? services})
    : main = MainHost(room: options.concurrency, services: services),
      background = backgroundHost(registry: registry, options: options);

  /// The host of the background tasks when [isBackground], of the other
  /// tasks otherwise.
  AttemptHost of(bool isBackground) => isBackground ? background : main;

  /// Stops every attempt and every worker, completing once they stopped.
  Future<void> dispose() => Future.wait([main.dispose(), background.dispose()]);
}
