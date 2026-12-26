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

import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:source_gen/source_gen.dart';

/// The const expression of the registry of [jobs], each `JobType` behind
/// the prefix [prefixes] gives its library, sorted by name:
/// `JobRegistry([$jobs0.uploadBackupJobType])`, or `JobRegistry.empty`.
///
/// Throws an [InvalidGenerationSourceError] when two of [jobs] share a
/// name, which would give one stored job two tasks.
String jobRegistryOf({required List<JobEntry> jobs, required Map<String, String> prefixes}) {
  if (jobs.isEmpty) return 'JobRegistry.empty';
  final sorted = [...jobs]
    ..sort((first, second) => '${first.name} ${first.className}'.compareTo('${second.name} ${second.className}'));
  final byName = <String, JobEntry>{};
  for (final job in sorted) {
    for (final name in [job.name, ...job.previousNames]) {
      if (byName[name] case final other?) {
        throw InvalidGenerationSourceError(
          "The job name '$name' is taken by both ${other.className} and ${job.className}, as a name or a previous "
          'name, so a stored job could not tell which task to build back: give one of them another name.',
        );
      }
      byName[name] = job;
    }
  }
  return 'JobRegistry([${sorted.map((job) => '${prefixes[job.libraryUri]}.${job.typeName}').toList().join(', ')}])';
}
