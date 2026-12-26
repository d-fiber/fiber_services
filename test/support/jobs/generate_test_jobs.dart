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

import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:fiber_services/src/tooling/generators/jobs/jobs_builder.dart';
import 'package:path/path.dart' as p;

import 'builder/resolved_declaration.dart';
import 'builder/sdk_path.dart';

/// The folders of the tasks of the tests, relative to the package.
const List<String> taskFolders = ['test/support/jobs/tasks', 'test/scenarios/support/backup'];

/// The parts the builder writes for the tasks of the tests, by path
/// relative to the package, as it writes them under `gen/jobs/` for the
/// files of an app.
Future<Map<String, String>> generateTestJobs() async {
  final root = Directory.current.absolute.path;
  final folders = taskFolders.map((folder) => p.join(root, folder)).toList();
  final collection = AnalysisContextCollection(includedPaths: folders, sdkPath: dartSdkPath());
  final context = collection.contextFor(folders.first);
  final paths = [
    for (final folder in folders)
      for (final entity in Directory(folder).listSync())
        if (entity is File && entity.path.endsWith('.dart') && !entity.path.endsWith('.g.dart')) entity.path,
  ]..sort();
  final parts = <String, String>{};
  for (final path in paths) {
    final result = await context.currentSession.getResolvedLibrary(path);
    if (result is! ResolvedLibraryResult) continue;
    final relative = p.posix.joinAll(p.split(p.relative(path, from: root)));
    final part = await jobsPartOf(library: result.element, path: relative, declarationOf: resolvedDeclarationOf);
    final partPath = jobPartPath(relative);
    if (part != null && partPath != null) parts[partPath] = part;
  }
  return parts;
}

/// Writes the parts of the tasks of the tests again, after a change of the
/// builder or of a task:
/// `dart run test/support/jobs/generate_test_jobs.dart`.
Future<void> main() async {
  for (final MapEntry(key: path, value: part) in (await generateTestJobs()).entries) {
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(part);
  }
}
