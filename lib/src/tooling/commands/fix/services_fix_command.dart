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

import 'package:fiber_services/src/tooling/commands/fix/build_inputs.dart';
import 'package:fiber_services/src/tooling/commands/fix/migrations/event_parts.dart';
import 'package:fiber_services/src/tooling/commands/fix/migrations/ios_background_setup.dart';
import 'package:fiber_services/src/tooling/commands/fix/migrations/job_migration.dart';
import 'package:fiber_services/src/tooling/commands/fix/migrations/preference_migration.dart';
import 'package:path/path.dart' as p;

/// Runs the quick fixes of a services package until they converge,
/// running the build each time they create or change a group of log
/// messages, a job or a `part`.
///
/// It first sets up the iOS app for the background jobs with an
/// [IosBackgroundSetup], names the default value of each
/// `PreferenceBoolean` `defaultValue:` with a [PreferenceMigration], then
/// brings the jobs to the shape of fiber_services 4 with a
/// [JobMigration], `@Job.background` and `every:` included, declares the
/// part of each file that holds a job, declares the part and the imports
/// of the events with [EventParts], and builds when that changed a file.
///
/// The fix of `typed_log_messages_only` writes a group of log messages and
/// the `part` of its generated file, and the calls it writes, such as
/// `log.tasks.added()`, only resolve once the build wrote that file: the
/// command builds, then fixes again what the new code reports, until a
/// round changes nothing the build reads. A `part` whose file is missing is
/// built first.
///
/// ```dart
/// final command = ServicesFixCommand(
///   directory: Directory.current,
///   fix: (arguments) => runFixCommand(arguments: arguments, lints: lints),
///   build: () => ServicesBuildCommand.build.run(const <String>[]),
/// );
/// exitCode = await command.run(arguments);
/// ```
final class ServicesFixCommand {
  /// The most builds in one run, so that fixes that keep changing the logs
  /// cannot loop.
  static const int maxBuilds = 5;

  /// The root of the services package.
  final Directory directory;

  /// Runs the quick fixes on the files and folders it is given, and returns
  /// the exit code.
  final Future<int> Function(List<String>) fix;

  /// Runs the build once, and returns its exit code.
  final Future<int> Function() build;

  /// Writes what the command does between two rounds.
  final void Function(String) write;

  /// A command on the package in [directory].
  const ServicesFixCommand({required this.directory, required this.fix, required this.build, this.write = _writeLine});

  /// Fixes the files and folders of [arguments], or the whole package, and
  /// returns the exit code: the first one of a fix or a build that is not
  /// `0`.
  Future<int> run(List<String> arguments) async {
    if (arguments.contains('-h') || arguments.contains('--help')) return fix(arguments);
    final lib = Directory(p.join(directory.path, 'lib'));
    for (final file in IosBackgroundSetup(directory).run()) {
      write('Set up $file for the background jobs on iOS.');
    }
    if (PreferenceMigration(directory).run()) {
      write('PreferenceBoolean(defaultValue:) is now PreferenceBoolean(isOnByDefault:).');
    }
    final migration = JobMigration(directory);
    final events = EventParts(directory);
    final isMigrated = migration.run();
    if (isMigrated) write('The jobs moved to the shape of fiber_services 4: building first.');
    final isEventsFixed = events.run();
    if (isEventsFixed) write('The parts and the imports of the events were declared: building first.');
    if (isMigrated || isEventsFixed) {
      final built = await build();
      if (built != 0) return built;
    }
    final missing = BuildInputs.missingPartsOf(lib);
    if (missing.isNotEmpty) {
      write('Building first, for ${missing.join(', ')}.');
      final built = await build();
      if (built != 0) return built;
    }
    for (var builds = 0; ; builds++) {
      final before = BuildInputs.of(lib);
      final fixed = await fix(arguments);
      if (fixed != 0) return fixed;
      migration.run();
      events.run();
      if (BuildInputs.of(lib).isSameAs(before)) return 0;
      if (builds == maxBuilds) {
        write('The log messages still change after $maxBuilds builds: run the build, then fix again.');
        return 1;
      }
      write('The fixes changed the log messages, the jobs, the events or the parts: building, then fixing again.');
      final built = await build();
      if (built != 0) return built;
    }
  }
}

/// Writes [line] on the terminal the command runs in.
void _writeLine(String line) => stdout.writeln(line);
