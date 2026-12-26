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
import 'package:fiber_services/src/tooling/generators/events/reading/event_reader.dart';
import 'package:fiber_services/src/tooling/generators/events/writing/events_part_writer.dart';
import 'package:fiber_services/src/tooling/shared/names/library_names.dart';
import 'package:fiber_services/src/tooling/shared/part_layout.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

/// The folder, under `lib/`, that holds the parts the builder writes, in
/// the same tree as the files they belong to.
const String eventPartsFolder = 'gen/events';

/// Where the builder writes the parts of the events.
const PartLayout eventParts = PartLayout(eventPartsFolder);

/// The registry of the folders of the events, relative to `lib/`.
const String eventRegistryFile = '$eventPartsFolder/events.g.dart';

/// The names of `fiber_services` the part of a file writes.
const List<String> _ownNames = ['EventName', 'EventStream', 'EventsWriter'];

/// The path of the part of the file [path], both relative to the root of
/// the package, in the tree of the file below `src/features/`, or else
/// below `src/`: `lib/src/payments/payment_service.dart` gives
/// `lib/gen/events/payments/payment_service.g.dart`. Null when [path] is
/// not in `lib/`.
String? eventPartPath(String path) => path.startsWith('lib/') ? eventParts.pathOf(path) : null;

/// The part of [library], the file [path] relative to the root of its
/// package, written at [eventPartPath], or `null` when it holds no
/// `@Event`.
///
/// Throws an [InvalidGenerationSourceError] when a class cannot be an
/// event, or when the library does not declare the part where the builder
/// writes it, or does not import the registry its part needs.
String? eventsPartOf({required LibraryElement library, required String path}) {
  final partPath = eventPartPath(path);
  final reader = EventReader(library);
  if (partPath == null || reader.classes.isEmpty) return null;
  final element = reader.classes.first;
  final partUri = p.posix.relative(partPath, from: p.posix.dirname(path));
  checkEventsPart(library: library, fileName: p.posix.basename(path), partUri: partUri);
  final folders = PartLayout.foldersOf(path);
  final events = reader.eventsOf(path: path, folders: folders);
  final own = LibraryNames(library).prefixOf(
    names: _ownNames,
    refuse: (reason) => throw InvalidGenerationSourceError('@Event class ${element.name} $reason.', element: element),
  );
  final registry = folders.isEmpty ? '' : _registryPrefixOf(library: library, path: path);
  return writeEventsPart(
    partOf: p.posix.relative(path, from: p.posix.dirname(partPath)),
    events: events,
    own: own,
    registry: registry,
    source: library.firstFragment.source.contents.data,
  );
}

/// Refuses [library], the file [fileName] that holds an `@Event` class,
/// when it does not declare its part at [partUri], with the line to write.
void checkEventsPart({required LibraryElement library, required String fileName, required String partUri}) {
  final expected = library.uri.resolve(partUri);
  final declared = [
    for (final part in library.firstFragment.partIncludes)
      if (part.uri case DirectiveUriWithRelativeUriString(:final relativeUriString)) relativeUriString,
  ];
  if (declared.any((uri) => library.uri.resolve(uri) == expected)) return;
  final element = EventReader.eventClassesOf(library).first;
  final misplaced = declared.where((uri) => uri.contains('$eventPartsFolder/')).firstOrNull;
  if (misplaced != null) {
    throw InvalidGenerationSourceError(
      "$fileName declares part '$misplaced', where the builder does not "
      "write the code of its events: replace it with part '$partUri';.",
      element: element,
    );
  }
  throw InvalidGenerationSourceError(
    "$fileName holds the @Event class ${element.name}: add part '$partUri'; "
    'below its imports, or run dart run fiber_services:fix.',
    element: element,
  );
}

/// The prefix [library], the file [path], imports the registry of the
/// folders with, such as `events.`, or empty; refused when it does not
/// import it.
String _registryPrefixOf({required LibraryElement library, required String path}) {
  final registry = Uri.parse('package:${library.uri.pathSegments.first}/$eventRegistryFile');
  for (final import in library.firstFragment.libraryImports) {
    if (import.uri case DirectiveUriWithRelativeUriString(:final relativeUriString)
        when library.uri.resolve(relativeUriString) == registry) {
      final prefix = import.prefix?.name;
      return prefix == null ? '' : '$prefix.';
    }
  }
  final element = EventReader.eventClassesOf(library).first;
  throw InvalidGenerationSourceError(
    "${p.posix.basename(path)} holds the @Event class ${element.name}: add import '$registry'; "
    'which declares its folders under events, or run dart run fiber_services:fix.',
    element: element,
  );
}

/// Writes the part of each file of `lib/` that holds an `@Event` class
/// under `lib/gen/events/`, in the tree of the file (see [eventPartPath]):
/// the member of each event under `events.<folders>`, and its `send` for
/// the file alone.
///
/// A file matches several of its build extensions, the first of which
/// gives its part, so it declares a few outputs it never writes.
final class EventsBuilder implements Builder {
  /// The builder of the parts of the events.
  const EventsBuilder();

  @override
  Map<String, List<String>> get buildExtensions => const {
    '^lib/src/features/{{}}.dart': ['lib/$eventPartsFolder/{{}}.g.dart'],
    '^lib/src/{{}}.dart': ['lib/$eventPartsFolder/{{}}.g.dart'],
    '^lib/{{}}.dart': ['lib/$eventPartsFolder/{{}}.g.dart'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    if (input.path.endsWith('.g.dart') ||
        !EventReader.mayDeclare(await buildStep.readAsString(input)) ||
        !await buildStep.resolver.isLibrary(input)) {
      return;
    }
    final part = eventsPartOf(library: await buildStep.resolver.libraryFor(input), path: input.path);
    final partPath = eventPartPath(input.path);
    if (part == null || partPath == null) return;
    await buildStep.writeAsString(AssetId(input.package, partPath), part);
  }
}
