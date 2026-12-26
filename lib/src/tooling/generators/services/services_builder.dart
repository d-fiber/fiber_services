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
import 'package:fiber_services/src/tooling/generators/analytika/reading/analytics_group_declaration.dart';
import 'package:fiber_services/src/tooling/generators/analytika/reading/analytics_group_reader.dart';
import 'package:fiber_services/src/tooling/generators/events/events_builder.dart';
import 'package:fiber_services/src/tooling/generators/events/models/event_spec.dart';
import 'package:fiber_services/src/tooling/generators/events/writing/event_registry_writer.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:fiber_services/src/tooling/generators/permissions/models/permission_use.dart';
import 'package:fiber_services/src/tooling/generators/permissions/writing/permissions_json_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/preference_key_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/preference_keys.dart';
import 'package:fiber_services/src/tooling/generators/services/service_collector.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/fakes_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/services_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/traced_writer.dart';
import 'package:glob/glob.dart';

/// The second pass of the builder: gathers the services every library
/// saved and the `@Initialize` functions of `lib/init.dart`, and writes
/// `lib/gen/services.g.dart`, which calls those functions first, lists the
/// `JobType` of every `@Job` class in `FiberServices.jobRegistry` for the
/// queue of the jobs, and registers the model of each object preference. It writes `lib/gen/fakes.g.dart` too, the fake of the
/// contract of each service, for the tests. It stops the build first when two preferences of the
/// package share a key.
final class ServicesBuilder implements Builder {
  /// The services the first pass saved, one file per library.
  static final Glob _saved = Glob('lib/**.service.json');

  /// The keys of the preferences the first pass saved, one file per
  /// library.
  static final Glob _savedPreferences = Glob('lib/**.preference.json');

  /// The `@Job` classes the first pass saved, one file per library.
  static final Glob _savedJobs = Glob('lib/**.job.json');

  /// The `@Event` classes the first pass saved, one file per library.
  static final Glob _savedEvents = Glob('lib/**.event.json');

  /// The uses of `permissions` the first pass saved, one file per library.
  static final Glob _savedPermissions = Glob('lib/**.permission.json');

  /// What the native files need for the permissions, relative to the
  /// package, which `fiber build` reads.
  static const String _permissions = 'lib/gen/permissions.json';

  /// The registry of the folders of the events, relative to the package.
  static const String _eventRegistry = 'lib/$eventRegistryFile';

  /// The file this pass writes, relative to the package.
  static const String _output = 'lib/gen/services.g.dart';

  /// The fakes of the contracts, relative to the package.
  static const String _fakes = 'lib/gen/fakes.g.dart';

  /// The traced classes of the timed services, relative to the package.
  static const String _traced = 'lib/gen/traced.g.dart';

  @override
  Map<String, List<String>> get buildExtensions => const {
    r'$lib$': [
      'gen/services.g.dart',
      'gen/fakes.g.dart',
      'gen/traced.g.dart',
      'gen/permissions.json',
      eventRegistryFile,
    ],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final preferences = await _savedPreferenceKeys(buildStep);
    checkPreferenceKeys(preferences);
    final services = await _savedServices(buildStep);
    final initializers = await _savedInitializers(buildStep);
    final jobs = await _savedJobEntries(buildStep);
    final events = await _savedEventSpecs(buildStep);
    final package = buildStep.inputId.package;
    final permissions = await _savedPermissionUses(buildStep);
    if (permissions.isNotEmpty) {
      await buildStep.writeAsString(
        AssetId(package, _permissions),
        writePermissionsJson(package: package, uses: permissions),
      );
    }
    final analytics = await _analyticsOf(buildStep);
    if (events.isNotEmpty) {
      checkEventRegistry(
        events: events,
        classNames: [
          for (final service in services) ...[service.className, service.typeName],
          for (final event in events) event.className,
        ],
      );
      if (events.any((event) => event.folders.isNotEmpty)) {
        await buildStep.writeAsString(AssetId(package, _eventRegistry), writeEventRegistry(events));
      }
    }
    if (services.isEmpty && initializers.isEmpty && jobs.isEmpty && events.isEmpty) return;
    await buildStep.writeAsString(
      AssetId(package, _output),
      writeServices(
        services: services,
        analytics: analytics,
        jobs: jobs,
        initializers: initializers,
        package: package,
        preferenceModels: [
          for (final preference in preferences)
            if (preference.model case final model?) model,
        ],
        permissions: permissionKindsOf(permissions),
      ),
    );
    if (writeFakes(services: services, events: events) case final fakes?) {
      await buildStep.writeAsString(AssetId(package, _fakes), fakes);
    }
    if (writeTraced(services) case final traced?) {
      await buildStep.writeAsString(AssetId(package, _traced), traced);
    }
  }

  /// The `@Analytics` groups of the files of `lib/`, each one with the
  /// `package:` URI of its library as its path.
  static Future<List<AnalyticsGroupDeclaration>> _analyticsOf(BuildStep buildStep) async {
    final package = buildStep.inputId.package;
    final groups = <AnalyticsGroupDeclaration>[];
    await for (final asset in buildStep.findAssets(Glob('lib/**.dart'))) {
      if (asset.path.endsWith('.g.dart') || asset.path.startsWith('lib/gen/')) continue;
      final source = await buildStep.readAsString(asset);
      if (!AnalyticsGroupReader.mayDeclare(source)) continue;
      groups.addAll(
        AnalyticsGroupDeclaration.readAll(source: source, path: 'package:$package/${asset.path.substring(4)}'),
      );
    }
    return groups;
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

  /// Every use of `permissions` the first pass saved.
  static Future<List<PermissionUse>> _savedPermissionUses(BuildStep buildStep) async {
    final uses = <PermissionUse>[];
    await for (final asset in buildStep.findAssets(_savedPermissions)) {
      if (jsonDecode(await buildStep.readAsString(asset)) case final List<Object?> saved) {
        for (final use in saved) {
          if (use case final Map<String, Object?> json) uses.add(PermissionUse.fromJson(json));
        }
      }
    }
    return uses;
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

  /// Every `@Event` class the first pass saved, sorted by library and
  /// class, so that the generated files do not depend on the order the
  /// files are found in.
  static Future<List<EventSpec>> _savedEventSpecs(BuildStep buildStep) async {
    final events = <EventSpec>[];
    await for (final asset in buildStep.findAssets(_savedEvents)) {
      if (jsonDecode(await buildStep.readAsString(asset)) case final List<Object?> saved) {
        for (final event in saved) {
          if (event case final Map<String, Object?> json) {
            events.add(EventSpec.fromJson(json));
          }
        }
      }
    }
    return events..sort(
      (first, second) => '${first.libraryUri}#${first.className}'.compareTo('${second.libraryUri}#${second.className}'),
    );
  }

  /// Every `@Job` class the first pass saved, sorted by library and class,
  /// so that the generated file does not depend on the order the files are
  /// found in.
  static Future<List<JobEntry>> _savedJobEntries(BuildStep buildStep) async {
    final jobs = <JobEntry>[];
    await for (final asset in buildStep.findAssets(_savedJobs)) {
      if (jsonDecode(await buildStep.readAsString(asset)) case final List<Object?> saved) {
        for (final job in saved) {
          if (job case final Map<String, Object?> json) {
            jobs.add(JobEntry.fromJson(json));
          }
        }
      }
    }
    return jobs..sort(
      (first, second) => '${first.libraryUri}#${first.className}'.compareTo('${second.libraryUri}#${second.className}'),
    );
  }
}
