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
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/jobs/reading/refusal.dart';

/// How the file of a `@Job` class names a type, so that its part, which
/// shares the imports of the file, writes the same name: `PhotoId`, or
/// `photos.PhotoId` behind an import prefix.
final class LibraryNames {
  /// The names of `fiber_services` the part writes.
  static const List<String> _ownNames = [
    'JobKey',
    'JobName',
    'JobParams',
    'JobQueue',
    'JobType',
    'JobsWriter',
    'PeriodicJob',
  ];

  /// The library the part belongs to.
  final LibraryElement library;

  /// The names of the library of [library].
  const LibraryNames(this.library);

  /// The prefix the library names `JobType`, `JobName` and `JobParams`
  /// with, such as `jobs.`, or empty, refused with [refuse] when it does not
  /// see them.
  String ownPrefix(Refusal refuse) => prefixOf(names: _ownNames, refuse: refuse);

  /// The prefix the library names [names] of `fiber_services` with, such
  /// as `services.`, or empty, refused with [refuse] when it does not see
  /// them.
  String prefixOf({required List<String> names, required Refusal refuse}) {
    final fragment = library.firstFragment;
    if (_seesOwnNames(scope: fragment.scope, names: names)) return '';
    for (final prefix in fragment.prefixes) {
      if (_seesOwnNames(scope: prefix.scope, names: names)) return '${prefix.name}.';
    }
    refuse(
      'is in a file that does not see ${names.join(', ')}, which its part '
      'needs: import package:fiber_services/fiber_services.dart without show '
      'or hide',
    );
  }

  /// The name the library gives [element], with the prefix of its import,
  /// refused with [refuse] when the library does not see it.
  String of({required Element element, required Refusal refuse}) {
    final name = element.name ?? '';
    final fragment = library.firstFragment;
    if (_isSeen(scope: fragment.scope, name: name, element: element)) return name;
    for (final prefix in fragment.prefixes) {
      if (_isSeen(scope: prefix.scope, name: name, element: element)) return '${prefix.name}.$name';
    }
    refuse(
      'names $name of ${element.library?.uri}, which its file does not '
      'import, so its part could not name it: import it in the file',
    );
  }

  /// The code of [type] as the library writes it, with its type arguments.
  String typeOf({required DartType type, required Refusal refuse}) {
    if (type is! InterfaceType) return type.getDisplayString();
    final name = of(element: type.element, refuse: refuse);
    if (type.typeArguments.isEmpty) return name;
    return '$name<${[for (final argument in type.typeArguments) typeOf(type: argument, refuse: refuse)].join(', ')}>';
  }

  static bool _isSeen({required Scope scope, required String name, required Element element}) =>
      scope.lookup(name).getter == element;

  static bool _seesOwnNames({required Scope scope, required List<String> names}) => names.every((name) {
    final element = scope.lookup(name).getter;
    return element != null && '${element.library?.uri}'.startsWith('package:fiber_services/');
  });
}
