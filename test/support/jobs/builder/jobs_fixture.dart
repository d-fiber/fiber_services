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

import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:fiber_services/src/tooling/commands/fix/migrations/job_migration.dart';
import 'package:fiber_services/src/tooling/generators/jobs/jobs_builder.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/job_reader.dart';
import 'package:fiber_services/src/tooling/generators/jobs/writing/job_registry_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/generated_imports.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

import 'resolved_declaration.dart';
import 'sdk_path.dart';

/// What the builder made of the files of one scenario.
final class BuildOutcome {
  /// The message the build stopped with, `null` when it went through.
  final String? error;

  /// The generated parts and the registry, `null` when the build stopped or
  /// found no job.
  final String? code;

  /// The compile errors of the generated files, of the tasks and of the
  /// usage file.
  final List<String> compileErrors;

  /// The outcome of a build that stopped with [error], or wrote [code]
  /// whose compile errors are [compileErrors].
  const BuildOutcome({required this.error, required this.code, required this.compileErrors});

  @override
  String toString() => 'error: $error\ncompile errors: ${compileErrors.join('\n')}\n$code';
}

/// A package `app` on disk, resolved by the analyzer with the real `jobs`,
/// `database` and Flutter, in which each scenario writes its tasks in a
/// folder of its own and runs the builder on them.
final class JobsFixture {
  final String _root;
  final AnalysisContext _context;

  JobsFixture._({required this._root, required this._context});

  /// A new package in the temporary folder.
  static Future<JobsFixture> create() async {
    final root = (await Directory.systemTemp.createTemp('jobs_fixture')).resolveSymbolicLinksSync();
    final source = File('.dart_tool/package_config.json');
    final json = jsonDecode(source.readAsStringSync()) as Map<String, Object?>;
    final packages = [
      for (final package in json['packages']! as List<Object?>)
        _absolute(package: package! as Map<String, Object?>, config: source.absolute.uri),
      {'name': 'app', 'rootUri': '../', 'packageUri': 'lib/'},
    ];
    File(p.join(root, '.dart_tool', 'package_config.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({'configVersion': 2, 'packages': packages}));
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync('name: app\n');
    Directory(p.join(root, 'lib')).createSync();
    final collection = AnalysisContextCollection(includedPaths: [root], sdkPath: dartSdkPath());
    return JobsFixture._(root: root, context: collection.contextFor(root));
  }

  static Map<String, Object?> _absolute({required Map<String, Object?> package, required Uri config}) => {
    ...package,
    'rootUri': '${config.resolve('${package['rootUri']}')}',
  };

  /// Deletes the package.
  void dispose() => Directory(_root).deleteSync(recursive: true);

  /// Writes [files] (paths relative to `lib/<scenario>/`), each with the
  /// part of its jobs declared as `fix` declares it unless [isPartAdded] is
  /// `false`, and runs the builder on them: the part of each file, and a
  /// `registry.dart` with the `registry` the services list. [usage], when
  /// given, is the body of a function that uses them, checked with them.
  Future<BuildOutcome> build({
    required String scenario,
    required Map<String, String> files,
    String? usage,
    bool isPartAdded = true,
  }) async {
    final folder = 'lib/$scenario';
    for (final MapEntry(:key, :value) in files.entries) {
      final path = '$folder/$key';
      _write(
        relative: path,
        content: isPartAdded ? JobMigration.migrate(source: value, path: path, registryClass: 'AppJobs') : value,
      );
    }
    await _context.applyPendingFileChanges();
    try {
      final parts = <String, String>{};
      final entries = <JobEntry>[];
      for (final library in await _librariesOf(folder)) {
        final path = p.posix.joinAll(p.split(p.relative(library.firstFragment.source.fullName, from: _root)));
        final part = await jobsPartOf(library: library, path: path, declarationOf: resolvedDeclarationOf);
        final partPath = jobPartPath(path);
        if (part == null || partPath == null) continue;
        parts[partPath] = part;
        entries.addAll(
          JobReader.jobClassesOf(library)
              .map(
                (element) => JobEntry(
                  name: JobReader.nameOf(element) ?? '',
                  className: element.name ?? '',
                  libraryUri: 'package:app/${p.posix.relative(path, from: 'lib')}',
                  previousNames: JobReader.previousNamesOf(element),
                ),
              )
              .toList(),
        );
      }
      if (parts.isEmpty) return const BuildOutcome(error: null, code: null, compileErrors: []);
      final prefixes = jobPrefixesOf(entries);
      final registry = [
        "import 'package:fiber_services/fiber_services.dart';",
        for (final MapEntry(key: library, value: prefix) in prefixes.entries) "import '$library' as $prefix;",
        '',
        'const JobRegistry registry = ${jobRegistryOf(jobs: entries, prefixes: prefixes)};',
      ].join('\n');
      final written = [
        for (final MapEntry(key: path, value: part) in parts.entries) _write(relative: path, content: part),
        _write(relative: '$folder/registry.dart', content: registry),
      ];
      final usagePath = usage == null
          ? null
          : _write(
              relative: '$folder/usage.dart',
              content: [
                "import 'package:fiber_services/fiber_services.dart';",
                "import 'package:app/$scenario/registry.dart';",
                for (final file in files.keys) "import 'package:app/$scenario/$file';",
                '',
                'void use() {',
                usage,
                '}',
              ].join('\n'),
            );
      await _context.applyPendingFileChanges();
      return BuildOutcome(
        error: null,
        code: [...parts.values, registry].join('\n'),
        compileErrors: [
          for (final path in written) ...await _errorsOf(path),
          for (final file in files.keys) ...await _errorsOf(p.join(_root, folder, file)),
          if (usagePath != null) ...await _errorsOf(usagePath),
        ],
      );
    } on InvalidGenerationSourceError catch (error) {
      return BuildOutcome(error: error.message, code: null, compileErrors: const []);
    }
  }

  Future<List<LibraryElement>> _librariesOf(String folder) async {
    final paths = [
      for (final entity in Directory(p.join(_root, folder)).listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            !entity.path.endsWith('.g.dart') &&
            p.basename(entity.path) != 'usage.dart' &&
            p.basename(entity.path) != 'registry.dart' &&
            JobReader.mayDeclare(entity.readAsStringSync()))
          entity.path,
    ]..sort();
    return [
      for (final path in paths)
        if (await _context.currentSession.getResolvedLibrary(path) case final ResolvedLibraryResult result)
          result.element,
    ];
  }

  String _write({required String relative, required String content}) {
    final path = p.join(_root, relative);
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    _context.changeFile(path);
    return path;
  }

  Future<List<String>> _errorsOf(String path) async {
    final result = await _context.currentSession.getErrors(path);
    if (result is! ErrorsResult) return ['$path: $result'];
    return [
      for (final diagnostic in result.diagnostics)
        if (diagnostic.severity == Severity.error) '${p.basename(path)}:${diagnostic.offset}: ${diagnostic.message}',
    ];
  }
}

/// A task file: the imports of `jobs` and [imports], then [body].
String taskFile({required String body, List<String> imports = const []}) => [
  "import 'package:fiber_services/fiber_services.dart';",
  for (final import in imports) "import '$import';",
  '',
  body,
].join('\n');

/// A task [className] named [name], whose constructor is [constructor]
/// and whose class declares [members].
String simpleTask({
  required String className,
  String name = 'task',
  String options = '',
  String constructor = '',
  String members = '',
  String modifier = 'final',
  List<String> imports = const [],
}) => taskFile(
  body:
      '''
@Job(name: '$name'$options)
$modifier class $className extends JobTask {
  ${constructor.isEmpty ? 'const $className();' : constructor}

  $members

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
  imports: imports,
);
