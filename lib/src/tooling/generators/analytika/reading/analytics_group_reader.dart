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

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/analytika/models/analytics_group_spec.dart';
import 'package:fiber_services/src/tooling/generators/analytika/reading/track_fields.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';
import 'package:fiber_services/src/tooling/shared/names/library_names.dart';
import 'package:source_gen/source_gen.dart';

/// The members of `AnalytikaWriter` and of every object, which no group may
/// be reached through.
const List<String> analytikaWriterMembers = [
  'errorShown',
  'funnel',
  'hashCode',
  'noSuchMethod',
  'retried',
  'runtimeType',
  'searched',
  'session',
  'toString',
];

/// The members of every object, and those of `AnalytikaTrack`, which no
/// event of a group may be named after.
const List<String> _takenTrackNames = [
  'count',
  'countSince',
  'hashCode',
  'lastAt',
  'name',
  'noSuchMethod',
  'runtimeType',
  'send',
  'timeToFirst',
  'toString',
];

/// The tags, the names and the names of events `@Analytics` accepts:
/// lowercase letters and digits, in words joined by one underscore,
/// starting with a letter.
final RegExp analyticsNameFormat = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

/// Reads the `@Analytics` groups of a library and refuses what the build
/// cannot write, as the build of `@Log` refuses its groups.
final class AnalyticsGroupReader {
  /// The library of the groups.
  final LibraryElement library;

  /// The reader of the groups of [library].
  const AnalyticsGroupReader(this.library);

  /// Whether [value] is the annotation [name] of fiber_services_analytika.
  static bool isAnnotation({required DartObject? value, required String name}) {
    final element = value?.type?.element;
    return element != null &&
        element.name == name &&
        '${element.library?.uri}'.startsWith('package:fiber_services_analytika/');
  }

  /// The `@Analytics` annotation of [element], or null.
  static DartObject? groupAnnotationOf(Element element) {
    for (final annotation in element.metadata.annotations) {
      final value = annotation.computeConstantValue();
      if (isAnnotation(value: value, name: 'Analytics')) return value;
    }
    return null;
  }

  /// The classes of [library] annotated with `@Analytics`.
  static List<ClassElement> groupClassesOf(LibraryElement library) => [
    for (final element in library.classes)
      if (groupAnnotationOf(element) != null) element,
  ];

  /// Whether [source] may hold an `@Analytics` group, before it is
  /// resolved.
  static bool mayDeclare(String source) => RegExp(r'@(?:\w+\.)?Analytics\(').hasMatch(source);

  /// The groups of the library, in the order of the file.
  List<AnalyticsGroupSpec> groups() =>
      groupClassesOf(library)
          .map((element) => _group(element: element, annotation: groupAnnotationOf(element)!))
          .toList();

  AnalyticsGroupSpec _group({required ClassElement element, required DartObject annotation}) {
    final className = element.name ?? '';
    Never refuse(String reason) => throw InvalidGenerationSourceError('$className $reason', element: element);
    if (!element.isAbstract || !element.isFinal) {
      refuse(
        'is not abstract final: declare abstract final class $className, so that only its generated part sends '
        'its events.',
      );
    }
    if (element.typeParameters.isNotEmpty) refuse('is generic: a group of analytics events takes no type parameter.');
    final tag = annotation.getField('tag')?.toStringValue() ?? '';
    if (tag.trim().isEmpty) refuse("has an empty tag: give @Analytics the tag of its events, such as tag: 'payment'.");
    if (!analyticsNameFormat.hasMatch(tag)) {
      refuse(
        "has the tag '$tag', which is not in snake_case: write it in lowercase letters, digits and underscores, "
        "starting with a letter, such as tag: '${_suggestion(tag)}'.",
      );
    }
    final name = annotation.getField('name')?.toStringValue();
    if (name != null && !analyticsNameFormat.hasMatch(name)) {
      refuse(
        "has the name '$name', which is not in snake_case: write it in lowercase letters, digits and underscores, "
        "starting with a letter, such as name: '${_suggestion(name)}'.",
      );
    }
    final getter = camelCase(name ?? tag);
    if (!isIdentifier(getter)) {
      refuse('would be analytika.$getter, which is a reserved word of Dart: give @Analytics a name.');
    }
    if (analytikaWriterMembers.contains(getter)) {
      refuse(
        'would be analytika.$getter, which AnalytikaWriter already has: give @Analytics another name, such as '
        "name: '${snakeCaseOf(getter)}_events'.",
      );
    }
    _refuseOtherMembers(element);
    final tracks = [
      for (final method in element.methods)
        if (!method.isStatic) _track(className: className, tag: tag, method: method),
    ];
    return AnalyticsGroupSpec(className: className, tag: tag, getter: getter, tracks: tracks);
  }

  void _refuseOtherMembers(ClassElement element) {
    final members = <ExecutableElement>[
      ...element.getters,
      ...element.setters,
      for (final method in element.methods)
        if (!method.isAbstract) method,
    ];
    for (final member in members) {
      if (member.isStatic) continue;
      throw InvalidGenerationSourceError(
        '${element.name} declares ${member.displayName}, which is not an analytics event: a group holds only '
        'abstract methods annotated with @Track, such as @Track() void succeeded({required int amountCents});.',
        element: member,
      );
    }
  }

  TrackSpec _track({required String className, required String tag, required MethodElement method}) {
    final methodName = method.name ?? '';
    final name = '$className.$methodName';
    Never refuse(String reason) => throw InvalidGenerationSourceError('$name $reason', element: method);
    final tracks = [
      for (final annotation in method.metadata.annotations)
        if (isAnnotation(value: annotation.computeConstantValue(), name: 'Track')) annotation,
    ];
    if (tracks.isEmpty) refuse('is not annotated with @Track: annotate it, so that the build writes its event.');
    if (tracks.length > 1) refuse('is annotated with @Track ${tracks.length} times: keep one.');
    if (method.returnType is! VoidType) {
      refuse('returns ${method.returnType.getDisplayString()}: an analytics event returns void.');
    }
    if (method.typeParameters.isNotEmpty) refuse('is generic: an analytics event takes no type parameter.');
    if (_takenTrackNames.contains(methodName)) {
      refuse('has the name of a member of AnalytikaTrack, which its event extends: give it another name.');
    }
    final names = LibraryNames(library);
    return TrackSpec(
      method: methodName,
      eventName: '${tag}_${snakeCaseOf(methodName)}',
      parameters: method.formalParameters
          .map((parameter) => _parameter(name: name, parameter: parameter, names: names))
          .toList(),
    );
  }

  TrackParameterSpec _parameter({
    required String name,
    required FormalParameterElement parameter,
    required LibraryNames names,
  }) {
    final parameterName = parameter.name ?? '';
    Never refuse(String reason) => throw InvalidGenerationSourceError('$name $reason', element: parameter);
    final type = parameter.type;
    if (!parameter.isNamed) {
      refuse(
        'takes $parameterName by position: make it named, as in '
        '{required ${type.getDisplayString()} $parameterName}.',
      );
    }
    final refusal = trackFieldRefusalOf(name: parameterName, type: type);
    if (refusal != null) refuse('takes $parameterName, $refusal');
    final isNullable = type.nullabilitySuffix == NullabilitySuffix.question;
    final written = names.typeOf(type: type, refuse: refuse);
    return TrackParameterSpec(
      name: parameterName,
      type: isNullable && !written.endsWith('?') ? '$written?' : written,
      kind: trackValueKindOf(type),
      isNullable: isNullable,
      isRequired: parameter.isRequiredNamed,
      defaultCode: parameter.defaultValueCode,
    );
  }

  /// [text] in snake_case, or `payment` when nothing of it is left.
  static String _suggestion(String text) {
    final snake = snakeCaseOf(text);
    return analyticsNameFormat.hasMatch(snake) ? snake : 'payment';
  }
}
