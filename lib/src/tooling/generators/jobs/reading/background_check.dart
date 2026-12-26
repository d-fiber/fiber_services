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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/main_only_finder.dart';
import 'package:fiber_services/src/tooling/generators/jobs/reading/task_use_finder.dart';
import 'package:fiber_services/src/tooling/shared/refusal.dart';

/// Refuses with [refuse] the background task whose code is [declaration]
/// when it names what only the main isolate has, or reads its service or
/// the helpers `log`, `analytika`, `daemon` and `events` of `JobTask`.
void checkBackgroundTask({required AstNode declaration, required TaskUseFinder uses, required Refusal refuse}) {
  if (uses.services.isNotEmpty) {
    refuse(
      'runs in a worker isolate (isBackground: true) but reads '
      'context.service, which only the main isolate has. Give the task what '
      'it needs as fields, or run it on the main isolate without isBackground',
    );
  }
  if (uses.helpers.firstOrNull case final helper?) {
    refuse(
      'runs in a worker isolate (isBackground: true) but reads $helper, '
      'which only the main isolate has. A background task gives what it would '
      'log in its answer, such as JobOutcome.fail(reason), and the queue logs '
      'each attempt; or run it on the main isolate without isBackground',
    );
  }
  final finder = MainOnlyFinder();
  declaration.accept(finder);
  if (finder.found case final found?) {
    refuse(
      'runs in a worker isolate (isBackground: true) but names $found, '
      'which only the main isolate has. Give the task what it needs as '
      'fields, or run it on the main isolate without isBackground',
    );
  }
}
