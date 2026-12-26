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
import 'package:fiber_services/src/tooling/generators/events/models/event_spec.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';
import 'package:source_gen/source_gen.dart';

/// Reads the `@Event` classes of a library, and refuses those the builder
/// could not write the code of.
final class EventReader {
  static const TypeChecker _event = TypeChecker.typeNamedLiterally('Event', inPackage: 'fiber_services');

  /// `Event(`, also behind an import prefix, or a `part` directive, whose
  /// file may hold an event.
  static final RegExp _mayDeclare = RegExp(r'''\bEvent\s*\(|\bpart\s+['"]''');

  /// The names the build accepts: lowercase letters and digits, in words
  /// joined by one underscore, starting with a letter.
  static final RegExp validName = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

  /// The members of every object, which no folder nor event may name under
  /// `events`.
  static const List<String> objectMembers = ['hashCode', 'noSuchMethod', 'runtimeType', 'toString'];

  /// The library the events are read in.
  final LibraryElement library;

  /// A reader of the events of [library].
  const EventReader(this.library);

  /// Whether [source] may declare an `@Event` class, or a part of one.
  static bool mayDeclare(String source) => _mayDeclare.hasMatch(source);

  /// The `@Event` classes of [library].
  static List<ClassElement> eventClassesOf(LibraryElement library) => [
    for (final element in library.classes)
      if (_event.hasAnnotationOf(element)) element,
  ];

  /// The name `@Event` gives [element], empty when it has none.
  static String nameOf(ClassElement element) =>
      _event.firstAnnotationOf(element)?.getField('name')?.toStringValue() ?? '';

  /// The `@Event` classes of the library.
  List<ClassElement> get classes => eventClassesOf(library);

  /// The events of the library, the file [path] under [folders], each one
  /// checked.
  ///
  /// Throws an [InvalidGenerationSourceError] on a class that cannot be an
  /// event, on a name that is not snake_case, and on two events, or a
  /// folder, giving one member.
  List<EventSpec> eventsOf({required String path, required List<String> folders}) {
    for (final folder in folders) {
      final name = camelCase(folder);
      if (!isIdentifier(name) || objectMembers.contains(name)) {
        throw InvalidGenerationSourceError(
          'The folder $folder of the @Event class ${classes.first.name} gives the member $name under events, '
          "which ${isIdentifier(name) ? 'every object already has' : 'Dart does not accept'}: rename the folder.",
          element: classes.first,
        );
      }
    }
    final seen = <String, String>{};
    final events = <EventSpec>[];
    for (final element in classes) {
      final event = _specOf(element: element, path: path, folders: folders);
      final other = seen[event.memberName];
      if (other != null || objectMembers.contains(event.memberName)) {
        throw InvalidGenerationSourceError(
          '@Event class ${event.className} gives the member ${event.memberName} under events, which '
          "${other == null ? 'every object already has' : 'the @Event class $other gives too'}: rename the class.",
          element: element,
        );
      }
      seen[event.memberName] = event.className;
      events.add(event);
    }
    return events;
  }

  EventSpec _specOf({required ClassElement element, required String path, required List<String> folders}) {
    final className = element.name ?? '';
    Never refuse(String reason) =>
        throw InvalidGenerationSourceError('@Event class $className $reason.', element: element);
    if (element.isPrivate) refuse('is private, so the services of other files could not listen to it');
    if (element.isAbstract) refuse('is abstract: an event is a plain final class, sent as it is built');
    if (element.typeParameters.isNotEmpty) refuse('has type parameters, which an event cannot have');
    for (final field in element.fields) {
      if (!field.isStatic && !field.isFinal && field.isOriginDeclaration) {
        refuse('has the field ${field.name}, which is not final: write it final, set by the constructor');
      }
    }
    if (!element.constructors.any((constructor) => constructor.isConst && !constructor.isFactory)) {
      refuse('has no const constructor: give it one whose parameters are its fields');
    }
    final name = nameOf(element);
    if (!validName.hasMatch(name)) {
      refuse(
        "is named '$name', which is not in snake_case starting with a letter: name it in lowercase letters, digits "
        "and underscores, such as '${wordsOf(className).join('_')}'",
      );
    }
    return EventSpec(name: name, className: className, libraryUri: '${library.uri}', path: path, folders: folders);
  }
}
