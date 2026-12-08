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

/// The builders of `fiber_services`: `lib/gen/services.g.dart` from the
/// `@Service` classes of the app, and `lib/gen/jobs.g.dart` from its `@Job`
/// tasks, so that the queue can store and run them.
library;

import 'package:build/build.dart';
import 'package:fiber_services/src/core/builder/service_collector.dart';
import 'package:fiber_services/src/core/builder/services_builder.dart';
import 'package:fiber_services/src/core/jobs/builder/jobs_builder.dart';
export 'package:fiber_services/src/core/jobs/builder/jobs_builder.dart'
    show jobsFile;
export 'package:fiber_services/src/core/jobs/builder/writing/jobs_writer.dart'
    show registryClassOf;

/// The first pass, which reads the `@Service` classes of each library.
///
/// The `root` option is the folder the getters of `Services` are grouped
/// from, `lib` by default. A first `src` folder under it is skipped, so a
/// service in `lib/src/app/` is read with `Services.app`:
///
/// ```yaml
/// targets:
///   $default:
///     builders:
///       fiber_services|services:
///         options:
///           root: lib/src/features
/// ```
Builder serviceCollector(BuilderOptions options) =>
    ServiceCollector(options.config['root'] as String? ?? 'lib');

/// The second pass, which writes `lib/gen/services.g.dart` from the
/// services the first pass read.
Builder servicesBuilder(BuilderOptions options) => ServicesBuilder();

/// Writes `lib/gen/jobs.g.dart` with the registry of every `@Job` task of
/// the package.
Builder jobsBuilder(BuilderOptions options) => const JobsBuilder();
