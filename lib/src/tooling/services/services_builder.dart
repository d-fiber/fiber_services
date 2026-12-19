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
import 'package:fiber_services/src/tooling/jobs/jobs_builder.dart';
import 'package:fiber_services/src/tooling/jobs/writing/jobs_writer.dart';
import 'package:fiber_services/src/tooling/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/services/models/preference_key_spec.dart';
import 'package:fiber_services/src/tooling/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/services/preference_keys.dart';
import 'package:fiber_services/src/tooling/services/service_collector.dart';
import 'package:fiber_services/src/tooling/services/writing/fakes_writer.dart';
import 'package:fiber_services/src/tooling/services/writing/services_writer.dart';
import 'package:glob/glob.dart';

/// The second pass of the builder: gathers the services every library
/// saved and the `@Initialize` functions of `lib/init.dart`, and writes
/// `lib/gen/services.g.dart`, which calls those functions first, and hands
/// the registry of `lib/gen/jobs.g.dart` to the queue of the jobs when the
/// builder of `jobs` wrote one before it, and registers the model of each
/// object preference. It writes `lib/gen/fakes.g.dart` too, the fake of the
/// contract of each service, for the tests. It stops the build first when two preferences of the
/// package share a key.
final class ServicesBuilder implements Builder {
  /// The services the first pass saved, one file per library.
  static final Glob _saved = Glob('lib/**.service.json');

  /// The keys of the preferences the first pass saved, one file per
  /// library.
  static final Glob _savedPreferences = Glob('lib/**.preference.json');

  /// The file this pass writes, relative to the package.
  static const String _output = 'lib/gen/services.g.dart';

  /// The fakes of the contracts, relative to the package.
  static const String _fakes = 'lib/gen/fakes.g.dart';

  @override
  Map<String, List<String>> get buildExtensions => const {
    r'$lib$': ['gen/services.g.dart', 'gen/fakes.g.dart'],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final preferences = await _savedPreferenceKeys(buildStep);
    checkPreferenceKeys(preferences);
    final services = await _savedServices(buildStep);
    final initializers = await _savedInitializers(buildStep);
    if (services.isEmpty && initializers.isEmpty) return;
    final package = buildStep.inputId.package;
    await buildStep.writeAsString(
      AssetId(package, _output),
      writeServices(
        services: services,
        jobs: await _jobRegistryOf(buildStep),
        initializers: initializers,
        preferenceModels: [
          for (final preference in preferences)
            if (preference.model case final model?) model,
        ],
      ),
    );
    if (writeFakes(services) case final fakes?) {
      await buildStep.writeAsString(AssetId(package, _fakes), fakes);
    }
  }

  /// The keys of every preference the first pass saved, sorted by where
  /// they are declared, so that the message does not depend on the order
  /// the files are found in.
  static Future<List<PreferenceKeySpec>> _savedPreferenceKeys(BuildStep buildStep) async {
    final preferences = <PreferenceKeySpec>[];
    await for (final asset in buildStep.findAssets(_savedPreferences)) {
      if (jsonDecode(await buildStep.readAsString(asset)) case final List<Object?> saved) {
        for (final preference in saved) {
          if (preference case final Map<String, Object?> json) {
            preferences.add(PreferenceKeySpec.fromJson(json));
          }
        }
      }
    }
    return preferences..sort((first, second) => first.location.compareTo(second.location));
  }

  /// The `@Initialize` functions the first pass saved from `lib/init.dart`,
  /// in the order of the file, empty when it saved none.
  static Future<List<InitializerSpec>> _savedInitializers(BuildStep buildStep) async {
    final saved = AssetId(buildStep.inputId.package, ServiceCollector.initFile).changeExtension('.initialize.json');
    if (!await buildStep.canRead(saved)) return const [];
    return [
      if (jsonDecode(await buildStep.readAsString(saved)) case final List<Object?> functions)
        for (final function in functions)
          if (function case final Map<String, Object?> json) InitializerSpec.fromJson(json),
    ];
  }

  /// Every service the first pass saved, sorted by class, so that the
  /// generated file does not depend on the order the files are found in.
  static Future<List<ServiceSpec>> _savedServices(BuildStep buildStep) async {
    final services = <ServiceSpec>[];
    await for (final asset in buildStep.findAssets(_saved)) {
      if (jsonDecode(await buildStep.readAsString(asset)) case final List<Object?> saved) {
        for (final service in saved) {
          if (service case final Map<String, Object?> json) {
            services.add(ServiceSpec.fromJson(json));
          }
        }
      }
    }
    return services..sort((first, second) => first.className.compareTo(second.className));
  }

  /// The registry of `lib/gen/jobs.g.dart`, `null` when the builder of
  /// `jobs` wrote no such file.
  static Future<TypeReference?> _jobRegistryOf(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    if (!await buildStep.canRead(AssetId(package, jobsFile))) return null;
    return TypeReference(name: registryClassOf(package), libraryUri: 'package:$package/gen/jobs.g.dart');
  }
}
