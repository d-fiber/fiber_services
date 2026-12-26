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
import 'dart:isolate';

/// A way to write `lib/gen/services.g.dart` of the services package it
/// runs in.
///
/// `dart run fiber_services:build` runs [build] and
/// `dart run fiber_services:watch` runs [rebuild], from the folder of the
/// package that holds the `@Service` classes.
enum ServicesBuildCommand {
  /// Writes the generated files once, then stops.
  build(command: 'build'),

  /// Writes the generated files, then writes them again each time a source
  /// file changes, until the process is stopped.
  rebuild(command: 'watch');

  /// The command of `build_runner` it runs.
  final String command;

  const ServicesBuildCommand({required this.command});

  /// Runs this command with the extra [arguments], such as `--verbose`,
  /// with the executable of `build_runner`, a dependency of this package,
  /// in an isolate of this process, and returns its exit code.
  Future<int> run(List<String> arguments) async {
    final library = await Isolate.resolvePackageUri(Uri.parse('package:build_runner/'));
    if (library == null) {
      stderr.writeln('fiber_services: build_runner is not resolved; run `dart pub get` first.');
      return 1;
    }
    final exited = ReceivePort();
    await Isolate.spawnUri(
      library.resolve('../bin/build_runner.dart'),
      [command, ...arguments],
      null,
      onExit: exited.sendPort,
    );
    await exited.first;
    return exitCode;
  }
}
