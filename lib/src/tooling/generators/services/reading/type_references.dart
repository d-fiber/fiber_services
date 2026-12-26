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
import 'package:analyzer/dart/element/type.dart';

import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';

/// The named types [type] is written with: itself, the types of its type
/// arguments and of their own arguments, `dart:core` left out since every
/// library sees it.
///
/// `Repository<User>` gives `Repository` and `User`, so that the generated
/// file imports the library of each.
List<TypeReference> typeReferencesOf(DartType type) {
  final references = <TypeReference>[];
  void add({required String? name, required LibraryElement library}) {
    if (name != null && !library.isDartCore) {
      references.add(TypeReference(name: name, libraryUri: '${library.uri}'));
    }
  }

  void visit(DartType type) {
    if (type.alias case final alias?) {
      add(name: alias.element.name, library: alias.element.library);
      alias.typeArguments.forEach(visit);
      return;
    }
    switch (type) {
      case InterfaceType(:final element, :final typeArguments):
        add(name: element.name, library: element.library);
        typeArguments.forEach(visit);
      case FunctionType(:final returnType, :final formalParameters):
        visit(returnType);
        for (final parameter in formalParameters) {
          visit(parameter.type);
        }
      default:
        break;
    }
  }

  visit(type);
  return references;
}
