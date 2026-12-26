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
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:fiber_services/src/tooling/generators/events/events_builder.dart';
import 'package:fiber_services/src/tooling/generators/events/models/event_spec.dart';
import 'package:fiber_services/src/tooling/generators/events/reading/event_reader.dart';
import 'package:fiber_services/src/tooling/generators/events/writing/event_registry_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/fakes_writer.dart';
import 'package:fiber_services/src/tooling/shared/part_layout.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

import '../jobs/builder/sdk_path.dart';

/// What the builder made of the files of one scenario.
final class EventsOutcome {
  /// The message the build stopped with, `null` when it went through.
  final String? error;

  /// The generated parts, the registry and the fakes, `null` when the build
  /// stopped or found no event.
  final String? code;

  /// The compile errors of the generated files, of the events and of the
  /// usage file.
  final List<String> compileErrors;

  /// The outcome of a build that stopped with [error], or wrote [code]
  /// whose compile errors are [compileErrors].
  const EventsOutcome({required this.error, required this.code, required this.compileErrors});

  @override
  String toString() => 'error: $error\ncompile errors: ${compileErrors.join('\n')}\n$code';
}

/// A package `app` on disk, resolved by the analyzer with the real
/// `fiber_services`, in which each scenario writes its files in a folder
/// of its own and runs the builders of the events on them.
final class EventsFixture {
  final String _root;
  final AnalysisContext _context;

  EventsFixture._({required this._root, required this._context});

  /// A new package in the temporary folder.
  static Future<EventsFixture> create() async {
    final root = (await Directory.systemTemp.createTemp('events_fixture')).resolveSymbolicLinksSync();
    final source = File('.dart_tool/package_config.json');
    final json = jsonDecode(source.readAsStringSync()) as Map<String, Object?>;
    final packages = [
      for (final package in json['packages']! as List<Object?>)
        {
          ...package! as Map<String, Object?>,
          'rootUri': '${source.absolute.uri.resolve('${(package as Map<String, Object?>)['rootUri']}')}',
        },
      {'name': 'app', 'rootUri': '../', 'packageUri': 'lib/'},
    ];
    File(p.join(root, '.dart_tool', 'package_config.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({'configVersion': 2, 'packages': packages}));
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync('name: app\n');
    Directory(p.join(root, 'lib')).createSync();
    final collection = AnalysisContextCollection(includedPaths: [root], sdkPath: dartSdkPath());
    return EventsFixture._(root: root, context: collection.contextFor(root));
  }

  /// Deletes the package.
  void dispose() => Directory(_root).deleteSync(recursive: true);

  /// Writes [files] (paths relative to `lib/<scenario>/`) and runs the
  /// builders on them: the part of each file, the registry and the fakes.
  /// [usage], when given, is the body of a function that uses them,
  /// checked with them.
  Future<EventsOutcome> build({required String scenario, required Map<String, String> files, String? usage}) async {
    final folder = 'lib/$scenario';
    for (final MapEntry(:key, :value) in files.entries) {
      _write(relative: '$folder/$key', content: value);
    }
    await _context.applyPendingFileChanges();
    try {
      final parts = <String, String>{};
      final events = <EventSpec>[];
      for (final path in _pathsOf(folder)) {
        final result = await _context.currentSession.getResolvedLibrary(path);
        if (result is! ResolvedLibraryResult) continue;
        final relative = p.posix.joinAll(p.split(p.relative(path, from: _root)));
        final part = eventsPartOf(library: result.element, path: relative);
        final partPath = eventPartPath(relative);
        if (part == null || partPath == null) continue;
        parts[partPath] = part;
        events.addAll(
          EventReader.eventClassesOf(result.element)
              .map(
                (element) => EventSpec(
                  name: EventReader.nameOf(element),
                  className: element.name ?? '',
                  libraryUri: 'package:app/${p.posix.relative(relative, from: 'lib')}',
                  path: relative,
                  folders: PartLayout.foldersOf(relative),
                ),
              )
              .toList(),
        );
      }
      if (parts.isEmpty) return const EventsOutcome(error: null, code: null, compileErrors: []);
      checkEventRegistry(events: events, classNames: const []);
      final registry = writeEventRegistry(events);
      final fakes = writeFakes(services: const [], events: events) ?? '';
      final written = [
        for (final MapEntry(key: path, value: part) in parts.entries) _write(relative: path, content: part),
        _write(relative: 'lib/$eventRegistryFile', content: registry),
        _write(relative: 'lib/gen/fakes.g.dart', content: fakes),
      ];
      final usagePath = usage == null
          ? null
          : _write(
              relative: '$folder/usage.dart',
              content: [
                "import 'package:fiber_services/fiber_services.dart';",
                "import 'package:app/gen/events/events.g.dart';",
                "import 'package:app/gen/fakes.g.dart';",
                for (final file in files.keys) "import 'package:app/$scenario/$file';",
                '',
                'void use(EventsWriter events) {',
                usage,
                '}',
              ].join('\n'),
            );
      await _context.applyPendingFileChanges();
      return EventsOutcome(
        error: null,
        code: [...parts.values, registry, fakes].join('\n'),
        compileErrors: [
          for (final path in written) ...await _errorsOf(path),
          for (final file in files.keys) ...await _errorsOf(p.join(_root, folder, file)),
          if (usagePath != null) ...await _errorsOf(usagePath),
        ],
      );
    } on InvalidGenerationSourceError catch (error) {
      return EventsOutcome(error: error.message, code: null, compileErrors: const []);
    }
  }

  List<String> _pathsOf(String folder) => [
    for (final entity in Directory(p.join(_root, folder)).listSync(recursive: true))
      if (entity is File &&
          entity.path.endsWith('.dart') &&
          !entity.path.endsWith('.g.dart') &&
          p.basename(entity.path) != 'usage.dart')
        entity.path,
  ]..sort();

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

/// A file of events of the folder [scenario], named [file]: its imports,
/// its part, then [body].
String eventFile({required String scenario, required String file, required String body, bool isPartDeclared = true}) =>
    [
      "import 'package:app/gen/events/events.g.dart';",
      "import 'package:fiber_services/fiber_services.dart';",
      '',
      if (isPartDeclared) "part '../gen/events/$scenario/${p.posix.basenameWithoutExtension(file)}.g.dart';",
      '',
      body,
    ].join('\n');
