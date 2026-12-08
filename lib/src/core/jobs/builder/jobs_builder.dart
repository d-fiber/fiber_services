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

import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:fiber_services/src/core/jobs/builder/model/job_spec.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/declaration_of.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/job_reader.dart';
import 'package:fiber_services/src/core/jobs/builder/writing/jobs_writer.dart';
import 'package:glob/glob.dart';

/// The path of the generated registry, relative to the package.
const String jobsFile = 'lib/gen/jobs.g.dart';

/// Writes `lib/gen/jobs.g.dart`, the registry of every `@Job` task of the
/// package, sorted by name, and nothing for a package without one.
final class JobsBuilder implements Builder {
  /// The builder of the registry.
  const JobsBuilder();

  @override
  Map<String, List<String>> get buildExtensions => const {
    r'$lib$': ['gen/jobs.g.dart'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    final ids = await buildStep.findAssets(Glob('lib/**.dart')).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final libraries = <LibraryElement>[];
    for (final id in ids) {
      if (id.path.endsWith('.g.dart') ||
          !JobReader.mayDeclare(await buildStep.readAsString(id)) ||
          !await buildStep.resolver.isLibrary(id)) {
        continue;
      }
      libraries.add(await buildStep.resolver.libraryFor(id));
    }
    final jobs = await readJobs(
      libraries: libraries,
      declarationOf: (element) =>
          buildStep.resolver.astNodeFor(element.firstFragment, resolve: true),
    );
    if (jobs.isEmpty) return;
    await buildStep.writeAsString(
      AssetId(package, jobsFile),
      writeJobs(jobs: jobs, package: package),
    );
  }
}

/// The jobs declared in [libraries], sorted by name.
Future<List<JobSpec>> readJobs({
  required List<LibraryElement> libraries,
  required DeclarationOf declarationOf,
}) async {
  final reader = JobReader(declarationOf);
  return [for (final library in libraries) ...await reader.jobsOf(library)]
    ..sort((a, b) => a.name.compareTo(b.name));
}
