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
import 'package:fiber_services/src/tooling/jobs/models/job_spec.dart';
import 'package:fiber_services/src/tooling/jobs/reading/declaration_of.dart';
import 'package:fiber_services/src/tooling/jobs/reading/job_reader.dart';
import 'package:fiber_services/src/tooling/jobs/writing/jobs_writer.dart';
import 'package:fiber_services/src/tooling/names/dart_names.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

/// The folder, under `lib/` and under `test/`, that holds the parts the
/// builder writes, in the same tree as the files they belong to.
const String jobPartsFolder = 'gen/jobs';

/// The path of the part of the file [path], both relative to the root of
/// the package, in the tree of the file below `src/features/`, or else
/// below `src/`: `lib/src/backup/backup_service.dart` gives
/// `lib/gen/jobs/backup/backup_service.g.dart`, as the parts of the log
/// messages under `lib/gen/log/`. Null when [path] is neither in `lib/` nor
/// in `test/`.
String? jobPartPath(String path) {
  final parts = p.posix.split(path);
  if (parts.length < 2 || !(parts.first == 'lib' || parts.first == 'test')) return null;
  final folders = parts.sublist(1, parts.length - 1);
  final isSrc = folders.isNotEmpty && folders.first == 'src';
  final isFeatures = isSrc && folders.length > 1 && folders[1] == 'features';
  return p.posix.joinAll([
    parts.first,
    ...p.posix.split(jobPartsFolder),
    ...folders.skip(isFeatures ? 2 : (isSrc ? 1 : 0)),
    '${p.posix.basenameWithoutExtension(parts.last)}.g.dart',
  ]);
}

/// The folders of the file [path], relative to the root of its package,
/// which lead to its jobs under `jobs`, as to its services under
/// `Services`: those between `lib/` or `test/` and the file, a first `src`
/// skipped. `lib/src/backup/backup_service.dart` gives `[backup]`.
List<String> jobFoldersOf(String path) {
  final folders = p.posix.split(p.posix.dirname(path)).skip(1).toList();
  return folders.firstOrNull == 'src' ? folders.sublist(1) : folders;
}

/// The members of `JobsWriter` and of every object, which no folder nor job
/// may name under `jobs`.
const List<String> _takenMembers = [
  'attempts',
  'byId',
  'byKey',
  'cancel',
  'cancelled',
  'done',
  'failed',
  'hashCode',
  'isPaused',
  'noSuchMethod',
  'ofState',
  'pause',
  'pending',
  'resume',
  'retry',
  'running',
  'runtimeType',
  'toString',
];

/// The members of every object, which no job may name in a folder.
const List<String> _objectMembers = ['hashCode', 'noSuchMethod', 'runtimeType', 'toString'];

/// Refuses the jobs of [library] whose member under `jobs`, after
/// [folders], would not compile or would hide another one.
void checkJobMembers({required LibraryElement library, required List<String> folders, required List<JobSpec> jobs}) {
  final element = JobReader.jobClassesOf(library).first;
  for (final folder in folders) {
    final name = camelCase(folder);
    if (!isIdentifier(name) || (folder == folders.first && _takenMembers.contains(name))) {
      throw InvalidGenerationSourceError(
        'The folder $folder of the @Job class ${element.name} gives the member $name under jobs, which '
        "${isIdentifier(name) ? 'JobsWriter already has' : 'Dart does not accept'}: rename the folder.",
        element: element,
      );
    }
  }
  final seen = <String, String>{};
  for (final job in jobs) {
    final name = job.memberName;
    final other = seen[name];
    final taken = folders.isEmpty ? _takenMembers : _objectMembers;
    if (other != null || taken.contains(name)) {
      throw InvalidGenerationSourceError(
        '@Job class ${job.className} gives the member $name under jobs, which '
        "${other == null ? 'is already taken' : 'the @Job class $other gives too'}: rename the class.",
        element: element,
      );
    }
    seen[name] = job.className;
  }
}

/// The part of [library], the file [path] relative to the root of its
/// package, written at [jobPartPath], or `null` when it holds no `@Job`.
///
/// Throws an [InvalidGenerationSourceError] when a class cannot be a job,
/// or when the library does not declare the part where the builder writes
/// it.
Future<String?> jobsPartOf({
  required LibraryElement library,
  required String path,
  required DeclarationOf declarationOf,
}) async {
  final partPath = jobPartPath(path);
  if (partPath == null || JobReader.jobClassesOf(library).isEmpty) return null;
  final partUri = p.posix.relative(partPath, from: p.posix.dirname(path));
  checkJobsPart(library: library, fileName: p.posix.basename(path), partUri: partUri);
  final jobs = await JobReader(declarationOf).jobsOf(library);
  final folders = jobFoldersOf(path);
  checkJobMembers(library: library, folders: folders, jobs: jobs);
  return writeJobsPart(
    partOf: p.posix.relative(path, from: p.posix.dirname(partPath)),
    jobs: jobs,
    folders: folders,
  );
}

/// Refuses [library], the file [fileName] that holds a `@Job` class, when
/// it does not declare its part at [partUri], with the line to write.
void checkJobsPart({required LibraryElement library, required String fileName, required String partUri}) {
  final expected = library.uri.resolve(partUri);
  final declared = [
    for (final part in library.firstFragment.partIncludes)
      if (part.uri case DirectiveUriWithRelativeUriString(:final relativeUriString)) relativeUriString,
  ];
  if (declared.any((uri) => library.uri.resolve(uri) == expected)) return;
  final element = JobReader.jobClassesOf(library).first;
  final misplaced = declared.where((uri) => uri.contains('$jobPartsFolder/')).firstOrNull;
  if (misplaced != null) {
    throw InvalidGenerationSourceError(
      "$fileName declares part '$misplaced', where the builder does not "
      "write the code of its jobs: replace it with part '$partUri';.",
      element: element,
    );
  }
  throw InvalidGenerationSourceError(
    "$fileName holds the @Job class ${element.name}: add part '$partUri'; "
    'below its imports, or run dart run fiber_services:fix.',
    element: element,
  );
}

/// Writes the part of each file of `lib/` and `test/` that holds a `@Job`
/// class under `gen/jobs/`, in the tree of the file (see [jobPartPath]):
/// the `JobType` of each task and how its fields are saved.
///
/// A file matches several of its build extensions, the first of which
/// gives its part, so it declares a few outputs it never writes.
final class JobsBuilder implements Builder {
  /// The builder of the parts of the jobs.
  const JobsBuilder();

  @override
  Map<String, List<String>> get buildExtensions => const {
    '^lib/src/features/{{}}.dart': ['lib/$jobPartsFolder/{{}}.g.dart'],
    '^lib/src/{{}}.dart': ['lib/$jobPartsFolder/{{}}.g.dart'],
    '^lib/{{}}.dart': ['lib/$jobPartsFolder/{{}}.g.dart'],
    '^test/src/features/{{}}.dart': ['test/$jobPartsFolder/{{}}.g.dart'],
    '^test/src/{{}}.dart': ['test/$jobPartsFolder/{{}}.g.dart'],
    '^test/{{}}.dart': ['test/$jobPartsFolder/{{}}.g.dart'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    if (input.path.endsWith('.g.dart') ||
        !JobReader.mayDeclare(await buildStep.readAsString(input)) ||
        !await buildStep.resolver.isLibrary(input)) {
      return;
    }
    final library = await buildStep.resolver.libraryFor(input);
    final part = await jobsPartOf(
      library: library,
      path: input.path,
      declarationOf: (element) => buildStep.resolver.astNodeFor(element.firstFragment, resolve: true),
    );
    final partPath = jobPartPath(input.path);
    if (part == null || partPath == null) return;
    await buildStep.writeAsString(AssetId(input.package, partPath), part);
  }
}
