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

import 'package:fiber_services/src/core/jobs/builder/reading/declaration_of.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/main_only_finder.dart';
import 'package:fiber_services/src/core/jobs/builder/reading/refusal.dart';

/// Refuses with [refuse] the background task [element] when its code, as
/// [declarationOf] finds it, names what only the main isolate has.
Future<void> checkBackgroundTask({
  required ClassElement element,
  required DeclarationOf declarationOf,
  required Refusal refuse,
}) async {
  final declaration = await declarationOf(element);
  if (declaration == null) return;
  final finder = MainOnlyFinder();
  declaration.accept(finder);
  if (finder.found case final found?) {
    refuse(
      'runs in a worker isolate (@Job.background) but names $found, '
      'which only the main isolate has. Give the task what it needs as '
      'fields, or run it on the main isolate with @Job',
    );
  }
}
