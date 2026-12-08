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

import 'dart:convert';

import 'package:build/build.dart';

import 'package:fiber_services/src/tooling/services/reading/service_reader.dart';

/// The first pass of the builder: reads the `@Service` classes of one
/// library with a [ServiceReader] and saves what the second pass needs in a
/// `.service.json`, kept in the build cache, never in the sources.
final class ServiceCollector implements Builder {
  /// Reads the services of each library.
  final ServiceReader _reader;

  /// A collector whose facades start at [root], the folder the getters of
  /// `Services` are grouped from.
  ServiceCollector(String root) : _reader = ServiceReader(root);

  @override
  Map<String, List<String>> get buildExtensions => const {
    '.dart': ['.service.json'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final input = buildStep.inputId;
    if (!input.path.startsWith('lib/') ||
        input.path.endsWith('.g.dart') ||
        !ServiceReader.mayDeclareService(await buildStep.readAsString(input)) ||
        !await buildStep.resolver.isLibrary(input)) {
      return;
    }
    final services = _reader.servicesOf(
      library: await buildStep.inputLibrary,
      path: input.path,
    );
    if (services.isEmpty) return;
    await buildStep.writeAsString(
      input.changeExtension('.service.json'),
      jsonEncode([for (final service in services) service.toJson()]),
    );
  }
}
