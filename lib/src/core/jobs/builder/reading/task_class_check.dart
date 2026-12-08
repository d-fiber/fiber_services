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
import 'package:fiber_services/src/core/jobs/builder/reading/refusal.dart';
import 'package:source_gen/source_gen.dart';

/// Finds `JobTask`, which every task extends, by name so that the builder
/// does not load the package it reads.
const TypeChecker _task = TypeChecker.typeNamedLiterally(
  'JobTask',
  inPackage: 'fiber_services',
);

/// Refuses the `@Job` class [element] with [refuse] unless the registry
/// can name it and build it back: a public, final, not generic class that
/// extends `JobTask`.
void checkTaskClass({required ClassElement element, required Refusal refuse}) {
  final className = element.name ?? '';
  if (!_task.isAssignableFromType(element.thisType)) {
    refuse(
      'does not extend JobTask, which holds run(): write `final class '
      '$className extends JobTask`',
    );
  }
  if (className.startsWith('_')) {
    refuse('is private, so the generated registry cannot name it');
  }
  if (element.isAbstract || !element.isFinal) {
    refuse(
      'is not a final class, so a subclass could add fields the registry '
      'never stores: write `final class $className extends JobTask`',
    );
  }
  if (element.typeParameters.isNotEmpty) {
    refuse('is generic, so the registry cannot tell which type to build back');
  }
}
