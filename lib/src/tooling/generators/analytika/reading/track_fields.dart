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

/// The rules of the parameters of a `@Track`, the same as the rules
/// `analytics_field_type` and `analytics_no_personal_data` of
/// fiber_services_lints: a field of an event is a count, a choice or a
/// flag, never a text nor anything that names a person.
library;

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/analytika/models/analytics_group_spec.dart';
import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';

/// The words that, as a whole word of a name in camelCase or snake_case,
/// tell that it holds personal data. `card` counts only before `number`.
const List<String> trackPersonalWords = [
  'address',
  'advertising',
  'age',
  'bic',
  'birth',
  'birthday',
  'city',
  'contact',
  'country',
  'cvv',
  'device',
  'dob',
  'email',
  'gender',
  'gps',
  'iban',
  'id',
  'idfa',
  'ids',
  'imei',
  'ip',
  'lat',
  'latitude',
  'lng',
  'location',
  'longitude',
  'mail',
  'name',
  'password',
  'phone',
  'pin',
  'position',
  'postal',
  'postcode',
  'secret',
  'ssn',
  'street',
  'tel',
  'token',
  'user',
  'uuid',
  'zip',
];

/// Why a parameter [name] of [type] cannot be a field of an event, or
/// null when it can.
String? trackFieldRefusalOf({required String name, required DartType type}) {
  final erased = type.extensionTypeErasure;
  final display = type.getDisplayString();
  if (erased.isDartCoreString || (_isModel(erased) && _modelFields(erased).any(_isText))) {
    return 'which holds a text, $display: an event never keeps a text, which may be personal data. Keep its '
        'length, or an enum of the values that matter.';
  }
  final word = personalWordOf(name);
  if (word != null) {
    return "whose name holds '$word', which may be personal data: keep a count, a choice or a flag, named so.";
  }
  if (_isScalar(erased)) {
    final isOverEnum = type is InterfaceType && type.element is ExtensionTypeElement && _isEnum(erased);
    return isOverEnum ? '$display, an extension type over an enum: take the enum itself.' : null;
  }
  if (_isModel(erased)) {
    for (final field in _modelFields(erased)) {
      final fieldWord = personalWordOf(field.name ?? '');
      if (fieldWord != null) {
        return "a $display whose field ${field.name} holds '$fieldWord', which may be personal data.";
      }
      if (!_isScalar(field.type.extensionTypeErasure)) {
        return 'a $display whose field ${field.name} is a ${field.type.getDisplayString()}: the fields of a model '
            'an event keeps are numbers, bools and enums.';
      }
    }
    return null;
  }
  return 'a $display, which an event cannot keep: use a number, a bool, an enum, an extension type over a number '
      'or a bool, or a @Json model of them. A Duration becomes an int whose name carries the unit, such as '
      'openForMinutes.';
}

/// How a value of [type], which [trackFieldRefusalOf] accepts, is written into the
/// fields.
TrackValueKind trackValueKindOf(DartType type) {
  final erased = type.extensionTypeErasure;
  if (_isModel(erased)) return TrackValueKind.model;
  final isExtensionType = type is InterfaceType && type.element is ExtensionTypeElement;
  return _isEnum(erased) && !isExtensionType ? TrackValueKind.enumValue : TrackValueKind.plain;
}

/// The word of [name] that tells it holds personal data, such as `email`
/// of `userEmail`, or null when it holds none.
String? personalWordOf(String name) {
  final words = wordsOf(name);
  for (var index = 0; index < words.length; index++) {
    final word = words[index];
    if (trackPersonalWords.contains(word)) return word;
    if (word == 'card' && index + 1 < words.length && words[index + 1] == 'number') return 'card number';
  }
  return null;
}

bool _isText(FieldElement field) => field.type.extensionTypeErasure.isDartCoreString;

bool _isScalar(DartType type) =>
    type.isDartCoreInt || type.isDartCoreDouble || type.isDartCoreNum || type.isDartCoreBool || _isEnum(type);

bool _isEnum(DartType type) => type is InterfaceType && type.element is EnumElement;

bool _isModel(DartType type) =>
    type is InterfaceType &&
    type.element.metadata.annotations.any((annotation) {
      final element = annotation.element;
      return element is ConstructorElement && element.enclosingElement.name == 'Json';
    });

List<FieldElement> _modelFields(DartType type) => [
  if (type is InterfaceType)
    for (final field in type.element.fields)
      if (!field.isStatic && field.isOriginDeclaration) field,
];
