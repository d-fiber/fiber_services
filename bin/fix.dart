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

import 'dart:io';

import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/fixer.dart';
import 'package:fiber_services/src/tooling/commands/build/services_build_command.dart';
import 'package:fiber_services/src/tooling/commands/fix/services_fix_command.dart';
import 'package:fiber_services_lints/fiber_services_lints.dart';

/// Applies the quick fixes of the Fiber lint rules to the services package, or to
/// the files and folders given, and runs the build each time they create or
/// change a group of log messages or a `part`, until nothing changes:
///
/// ```sh
/// dart run fiber_services:fix
/// dart run fiber_services:fix lib/tasks
/// ```
Future<void> main(List<String> arguments) async {
  final command = ServicesFixCommand(
    directory: Directory.current,
    fix: (targets) => runFixCommand(arguments: targets, lints: <Lint>[...commonLints, ...servicesLints]),
    build: () => ServicesBuildCommand.build.run(const <String>[]),
  );
  exitCode = await command.run(arguments);
}
