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

import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';

/// One `@Event` class, as the builder reads it in its file and the first
/// pass saves it for the registry of the folders and the fakes.
final class EventSpec {
  /// The name of `@Event`, such as `payment_succeeded`.
  final String name;

  /// The name of the class, such as `PaymentSucceeded`.
  final String className;

  /// The library that declares the class.
  final String libraryUri;

  /// The file of the class, relative to the root of its package.
  final String path;

  /// The folders that lead to the event under `events`, such as
  /// `[payments]`.
  final List<String> folders;

  /// The class [className] of the file [path], the library [libraryUri],
  /// named [name], under [folders].
  const EventSpec({
    required this.name,
    required this.className,
    required this.libraryUri,
    required this.path,
    required this.folders,
  });

  /// The spec saved as [json] by [toJson].
  factory EventSpec.fromJson(Map<String, Object?> json) => EventSpec(
    name: json['name'] as String? ?? '',
    className: json['className'] as String? ?? '',
    libraryUri: json['libraryUri'] as String? ?? '',
    path: json['path'] as String? ?? '',
    folders: [for (final folder in json['folders'] as List<Object?>? ?? const []) ?folder as String?],
  );

  /// The member of the event under its folder: `paymentSucceeded` for
  /// `PaymentSucceeded`.
  String get memberName => eventMemberNameOf(className);

  /// Where the event is, for the messages: `PaymentSucceeded of
  /// lib/src/payments/payment_service.dart`.
  String get location => '$className of $path';

  /// This spec as JSON, for [EventSpec.fromJson].
  Map<String, Object?> toJson() => {
    'name': name,
    'className': className,
    'libraryUri': libraryUri,
    'path': path,
    'folders': folders,
  };
}

/// The member of the event class [className] under its folder:
/// `paymentSucceeded` for `PaymentSucceeded`.
String eventMemberNameOf(String className) =>
    className.isEmpty ? className : '${className[0].toLowerCase()}${className.substring(1)}';

/// The class of the folder at the end of [folders] under `events`:
/// `PaymentsCardsEvents` for `[payments, cards]`.
String eventFolderClassOf(Iterable<String> folders) => '${folders.map(pascalCase).join()}Events';

/// The folders that lead to [events], each one with its parents, sorted.
List<List<String>> eventFolderPaths(List<EventSpec> events) {
  final paths = <String, List<String>>{};
  for (final event in events) {
    for (var depth = 1; depth <= event.folders.length; depth++) {
      final folders = event.folders.take(depth).toList();
      paths[folders.join('/')] = folders;
    }
  }
  return paths.values.toList()..sort((first, second) => first.join('/').compareTo(second.join('/')));
}
