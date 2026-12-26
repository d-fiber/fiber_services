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
import 'package:analyzer/dart/element/scope.dart';
import 'package:build/build.dart';
import 'package:fiber_services/src/tooling/generators/analytika/models/analytics_group_spec.dart';
import 'package:fiber_services/src/tooling/generators/analytika/reading/analytics_group_declaration.dart';
import 'package:fiber_services/src/tooling/generators/analytika/reading/analytics_group_reader.dart';
import 'package:fiber_services/src/tooling/generators/analytika/writing/analytika_part_writer.dart';
import 'package:fiber_services/src/tooling/shared/part_layout.dart';
import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

/// The folder, under `lib/` and under `test/`, that holds the parts the
/// builder writes, in the same tree as the files they belong to.
const String analytikaPartsFolder = 'gen/analytika';

/// Where the builder writes the parts of the analytics.
const PartLayout analytikaParts = PartLayout(analytikaPartsFolder);

/// The names of the analytics the part of a file writes.
const List<String> _ownNames = [
  'AnalytikaEventName',
  'AnalytikaGroups',
  'AnalytikaSent',
  'AnalytikaTrack',
  'ParityProps',
];

/// The path of the part of the file [path], both relative to the root of
/// the package, in the tree of the file below `src/features/`, or else
/// below `src/`: `lib/src/payments/payment_service.dart` gives
/// `lib/gen/analytika/payments/payment_service.g.dart`, as the parts of the
/// log messages under `lib/gen/log/`. Null when [path] is neither in `lib/`
/// nor in `test/`.
String? analytikaPartPath(String path) => analytikaParts.pathOf(path);

/// The part of [library], the file [path] relative to the root of its
/// package, written at [analytikaPartPath], or `null` when it holds no
/// `@Analytics` group. [others] are the groups of the other files of the
/// package, which no group of [library] may share a getter, a tag or the
/// name of an event with.
///
/// Throws an [InvalidGenerationSourceError] when a group cannot be
/// written, or when the library does not declare the part where the
/// builder writes it.
String? analytikaPartOf({
  required LibraryElement library,
  required String path,
  List<AnalyticsGroupDeclaration> others = const [],
}) {
  final partPath = analytikaPartPath(path);
  final classes = AnalyticsGroupReader.groupClassesOf(library);
  if (partPath == null || classes.isEmpty) return null;
  final first = classes.first;
  checkAnalytikaPart(
    library: library,
    fileName: p.posix.basename(path),
    partUri: p.posix.relative(partPath, from: p.posix.dirname(path)),
  );
  final groups = AnalyticsGroupReader(library).groups();
  _checkGroups(groups: groups, others: others, library: library, element: first, partPath: partPath);
  return writeAnalytikaPart(
    partOf: p.posix.relative(path, from: p.posix.dirname(partPath)),
    groups: groups,
    own: _ownPrefixOf(library: library, element: first),
  );
}

/// Refuses [library], the file [fileName] that holds an `@Analytics` group,
/// when it does not declare its part at [partUri], with the line to write.
void checkAnalytikaPart({required LibraryElement library, required String fileName, required String partUri}) {
  final expected = library.uri.resolve(partUri);
  final declared = [
    for (final part in library.firstFragment.partIncludes)
      if (part.uri case DirectiveUriWithRelativeUriString(:final relativeUriString)) relativeUriString,
  ];
  if (declared.any((uri) => library.uri.resolve(uri) == expected)) return;
  final element = AnalyticsGroupReader.groupClassesOf(library).first;
  final misplaced = declared.where((uri) => uri.contains('$analytikaPartsFolder/')).firstOrNull;
  if (misplaced != null) {
    throw InvalidGenerationSourceError(
      "$fileName declares part '$misplaced', where the builder does not write the code of its analytics: "
      "replace it with part '$partUri';.",
      element: element,
    );
  }
  throw InvalidGenerationSourceError(
    "$fileName holds the @Analytics group ${element.name}: add part '$partUri'; below its imports.",
    element: element,
  );
}

/// Refuses two groups with one getter or one tag, two events with one
/// name, and a class of the part whose name the library already declares
/// outside of the part at [partPath].
void _checkGroups({
  required List<AnalyticsGroupSpec> groups,
  required List<AnalyticsGroupDeclaration> others,
  required LibraryElement library,
  required Element element,
  required String partPath,
}) {
  final partEnd = partPath.substring(partPath.indexOf('/') + 1);
  final all = [
    ...others,
    for (final group in groups)
      AnalyticsGroupDeclaration(
        className: group.className,
        tag: group.tag,
        getter: group.getter,
        eventNames: [for (final track in group.tracks) track.eventName],
        path: '${library.uri}',
      ),
  ];
  for (final group in groups) {
    for (final other in all) {
      if (other.className == group.className && other.path == '${library.uri}') continue;
      if (other.getter == group.getter || other.tag == group.tag) {
        throw InvalidGenerationSourceError(
          '${group.className} and ${other.className} of ${other.path} are both analytika.${group.getter}, or share '
          "the tag '${group.tag}': give each group its own tag.",
          element: element,
        );
      }
      for (final track in group.tracks) {
        if (other.eventNames.contains(track.eventName)) {
          throw InvalidGenerationSourceError(
            '${group.className}.${track.method} and an event of ${other.className} of ${other.path} are both '
            'recorded as ${track.eventName}: rename one of the methods.',
            element: element,
          );
        }
      }
    }
    final seen = <String>[];
    for (final track in group.tracks) {
      if (seen.contains(track.eventName)) {
        throw InvalidGenerationSourceError(
          '${group.className} has two events recorded as ${track.eventName}: rename one of the methods.',
          element: element,
        );
      }
      seen.add(track.eventName);
    }
    for (final name in group.classNames) {
      final found = library.firstFragment.scope.lookup(name).getter;
      if (found != null && !'${found.firstFragment.libraryFragment?.source.uri}'.endsWith(partEnd)) {
        throw InvalidGenerationSourceError(
          '${group.className} gives the generated class $name, which its file already names: rename the class '
          'of the file, or the group.',
          element: element,
        );
      }
    }
  }
}

/// The prefix [library] names `AnalytikaGroups` and the other names of its
/// part with, such as `services.`, or empty.
String _ownPrefixOf({required LibraryElement library, required Element element}) {
  final fragment = library.firstFragment;
  if (_isSeeingOwnNames(fragment.scope)) return '';
  for (final prefix in fragment.prefixes) {
    if (_isSeeingOwnNames(prefix.scope)) return '${prefix.name}.';
  }
  throw InvalidGenerationSourceError(
    '@Analytics group ${element.name} is in a file that does not see ${_ownNames.join(', ')}, which its part needs: '
    'import package:fiber_services/fiber_services.dart without show or hide.',
    element: element,
  );
}

bool _isSeeingOwnNames(Scope scope) => _ownNames.every((name) => scope.lookup(name).getter != null);

/// Writes the part of each file of `lib/` and `test/` that holds an
/// `@Analytics` group under `gen/analytika/`, in the tree of the file (see
/// [analytikaPartPath]): the getter of each group on `analytika`, and the
/// track and the sent values of each of its events.
///
/// A file matches several of its build extensions, the first of which
/// gives its part, so it declares a few outputs it never writes.
final class AnalytikaBuilder implements Builder {
  /// The builder of the parts of the analytics.
  const AnalytikaBuilder();

  @override
  Map<String, List<String>> get buildExtensions => const {
    '^lib/src/features/{{}}.dart': ['lib/$analytikaPartsFolder/{{}}.g.dart'],
    '^lib/src/{{}}.dart': ['lib/$analytikaPartsFolder/{{}}.g.dart'],
    '^lib/{{}}.dart': ['lib/$analytikaPartsFolder/{{}}.g.dart'],
    '^test/src/features/{{}}.dart': ['test/$analytikaPartsFolder/{{}}.g.dart'],
    '^test/src/{{}}.dart': ['test/$analytikaPartsFolder/{{}}.g.dart'],
    '^test/{{}}.dart': ['test/$analytikaPartsFolder/{{}}.g.dart'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    if (input.path.endsWith('.g.dart') ||
        !AnalyticsGroupReader.mayDeclare(await buildStep.readAsString(input)) ||
        !await buildStep.resolver.isLibrary(input)) {
      return;
    }
    final part = analytikaPartOf(
      library: await buildStep.resolver.libraryFor(input),
      path: input.path,
      others: await _othersOf(buildStep),
    );
    final partPath = analytikaPartPath(input.path);
    if (part == null || partPath == null) return;
    await buildStep.writeAsString(AssetId(input.package, partPath), part);
  }

  /// The groups of the other files of the folder of the input, `lib/` or
  /// `test/`.
  static Future<List<AnalyticsGroupDeclaration>> _othersOf(BuildStep buildStep) async {
    final input = buildStep.inputId;
    final others = <AnalyticsGroupDeclaration>[];
    await for (final asset in buildStep.findAssets(Glob('${input.pathSegments.first}/**.dart'))) {
      if (asset == input || asset.path.endsWith('.g.dart')) continue;
      final source = await buildStep.readAsString(asset);
      if (!AnalyticsGroupReader.mayDeclare(source)) continue;
      others.addAll(AnalyticsGroupDeclaration.readAll(source: source, path: asset.path));
    }
    return others;
  }
}
