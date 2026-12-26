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
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:fiber_services/src/tooling/generators/permissions/models/permission_use.dart';
import 'package:fiber_services/src/tooling/generators/permissions/reading/permission_reader.dart';
import 'package:fiber_services/src/tooling/generators/permissions/reading/permission_use_error.dart';
import 'package:fiber_services/src/tooling/generators/permissions/writing/permissions_json_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/preference_key_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/preference_keys.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/initializer_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/preference_key_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_reader.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/fakes_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/services_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/traced_writer.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

/// What the first pass read from the files of one scenario.
final class _ReadFiles {
  final List<ServiceSpec> services;
  final List<InitializerSpec> initializers;
  final List<PreferenceKeySpec> preferences;
  final List<PermissionUse> permissions;

  const _ReadFiles({
    required this.services,
    required this.initializers,
    required this.preferences,
    required this.permissions,
  });
}

/// What the builder made of the files of one scenario.
final class BuildOutcome {
  /// The services the first pass read, empty when it stopped.
  final List<ServiceSpec> services;

  /// The message the build stopped with, `null` when it went through.
  final String? error;

  /// The generated `services.g.dart`, `null` when the build stopped or
  /// found no service.
  final String? code;

  /// The source of `lib/gen/fakes.g.dart`, `null` when no service has a
  /// fake.
  final String? fakes;

  /// The source of `lib/gen/traced.g.dart`, `null` when no service is
  /// timed.
  final String? traced;

  /// The compile errors of the generated file and of the usage file.
  final List<String> compileErrors;

  /// The `lib/gen/permissions.json` of the build, `null` when no service
  /// uses `permissions`.
  final String? permissions;

  /// The outcome of a build that stopped with [error], or wrote [code]
  /// whose compile errors are [compileErrors].
  const BuildOutcome({
    required this.services,
    required this.error,
    required this.code,
    required this.compileErrors,
    this.fakes,
    this.traced,
    this.permissions,
  });

  @override
  String toString() => 'error: $error\ncompile errors: ${compileErrors.join('\n')}\n$code\n$fakes\n$traced';
}

/// A package `app` on disk, resolved by the analyzer with the real
/// `service_core` and Flutter, in which each scenario writes its
/// services in a folder of its own and runs both passes of the builder on
/// them, the services saved as JSON between the two as in a real build.
final class ServiceFixture {
  final String _root;
  final AnalysisContext _context;

  ServiceFixture._({required this._root, required this._context});

  /// A new package in the temporary folder.
  static Future<ServiceFixture> create() async {
    final root = (await Directory.systemTemp.createTemp('services_fixture')).resolveSymbolicLinksSync();
    final source = File('.dart_tool/package_config.json');
    final json = jsonDecode(source.readAsStringSync()) as Map<String, Object?>;
    final packages = [
      for (final package in json['packages']! as List<Object?>)
        _absolute(package: package! as Map<String, Object?>, config: source.absolute.uri),
      {'name': 'app', 'rootUri': '../', 'packageUri': 'lib/'},
    ];
    File(p.join(root, '.dart_tool', 'package_config.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode({'configVersion': 2, 'packages': packages}));
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync('name: app\n');
    Directory(p.join(root, 'lib')).createSync();
    final flutter = packages.firstWhere((package) => package['name'] == 'flutter');
    final sdk = p.join(p.fromUri(Uri.parse('${flutter['rootUri']}')), '..', '..', 'bin', 'cache', 'dart-sdk');
    final collection = AnalysisContextCollection(includedPaths: [root], sdkPath: p.normalize(sdk));
    return ServiceFixture._(root: root, context: collection.contextFor(root));
  }

  static Map<String, Object?> _absolute({required Map<String, Object?> package, required Uri config}) => {
    ...package,
    'rootUri': '${config.resolve('${package['rootUri']}')}',
  };

  /// Deletes the package.
  void dispose() => Directory(_root).deleteSync(recursive: true);

  /// Writes [files] (paths relative to `lib/<scenario>/`) and runs the
  /// builder on them, with `lib/<scenario>` as its root. [usage], when
  /// given, is a library that uses the generated code, checked with it: it
  /// imports `package:app/<scenario>/gen/services.g.dart`.
  ///
  /// [removed] lists files of an earlier build of the same scenario to
  /// delete first, for a service deleted between two builds. [root], when
  /// given, is the folder of the scenario the facades start from, in place
  /// of the scenario itself.
  Future<BuildOutcome> build({
    required String scenario,
    required Map<String, String> files,
    String? usage,
    List<String> removed = const [],
    String? root,
  }) async {
    final folder = 'lib/$scenario';
    for (final file in removed) {
      final path = p.join(_root, folder, file);
      File(path).deleteSync();
      _context.changeFile(path);
    }
    for (final MapEntry(:key, :value) in files.entries) {
      _write(relative: '$folder/$key', content: value);
    }
    await _context.applyPendingFileChanges();
    final generated = p.join(_root, folder, 'gen', 'services.g.dart');
    final usagePath = p.join(_root, folder, 'usage.dart');
    try {
      final read = await _readFiles(folder: folder, root: root == null ? folder : '$folder/$root');
      checkPreferenceKeys(read.preferences);
      final services = read.services;
      final permissions = read.permissions.isEmpty
          ? null
          : writePermissionsJson(package: 'app', uses: read.permissions);
      if (services.isEmpty && read.initializers.isEmpty) {
        return BuildOutcome(services: services, error: null, code: null, compileErrors: const []);
      }
      final code = writeServices(
        services: services,
        initializers: read.initializers,
        preferenceModels: [
          for (final preference in read.preferences)
            if (preference.model case final model?) model,
        ],
        permissions: permissionKindsOf(read.permissions),
      );
      _write(relative: '$folder/gen/services.g.dart', content: code);
      final fakes = writeFakes(services: services);
      final fakesPath = p.join(_root, folder, 'gen', 'fakes.g.dart');
      if (fakes != null) {
        _write(relative: '$folder/gen/fakes.g.dart', content: fakes);
      } else if (File(fakesPath).existsSync()) {
        File(fakesPath).deleteSync();
        _context.changeFile(fakesPath);
      }
      final traced = writeTraced(services);
      final tracedPath = p.join(_root, folder, 'gen', 'traced.g.dart');
      if (traced != null) {
        _write(relative: '$folder/gen/traced.g.dart', content: traced);
      } else if (File(tracedPath).existsSync()) {
        File(tracedPath).deleteSync();
        _context.changeFile(tracedPath);
      }
      if (usage != null) {
        _write(relative: '$folder/usage.dart', content: usage);
      }
      await _context.applyPendingFileChanges();
      return BuildOutcome(
        services: services,
        error: null,
        code: code,
        fakes: fakes,
        traced: traced,
        permissions: permissions,
        compileErrors: [
          ...await _errorsOf(generated),
          if (fakes != null) ...await _errorsOf(fakesPath),
          if (traced != null) ...await _errorsOf(tracedPath),
          if (usage != null) ...await _errorsOf(usagePath),
        ],
      );
    } on InvalidGenerationSourceError catch (error) {
      return BuildOutcome(services: const [], error: error.message, code: null, compileErrors: const []);
    } on PermissionUseError catch (error) {
      return BuildOutcome(services: const [], error: '$error', code: null, compileErrors: const []);
    }
  }

  /// The services of every library in [folder], read as the first pass
  /// reads them with [root] as the root of the facades, saved to JSON and
  /// read back as the second pass does, then sorted by class as the second
  /// pass sorts them, and the `@Initialize` functions of `init.dart` in
  /// [folder], which stands for `lib/init.dart`.
  Future<_ReadFiles> _readFiles({required String folder, required String root}) async {
    final reader = ServiceReader(root);
    final initializerReader = InitializerReader('$folder/init.dart');
    final services = <ServiceSpec>[];
    final initializers = <InitializerSpec>[];
    final preferences = <PreferenceKeySpec>[];
    final permissions = <PermissionUse>[];
    final directory = Directory(p.join(_root, folder));
    final paths = [
      for (final entity in directory.listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            !entity.path.endsWith('.g.dart') &&
            p.basename(entity.path) != 'usage.dart')
          entity.path,
    ]..sort();
    for (final path in paths) {
      final source = File(path).readAsStringSync();
      final isInitializerPossible = InitializerReader.isInitializerPossible(source);
      final isPreferencePossible =
          PreferenceKeyReader.isPreferencePossible(source) || ServiceReader.isServicePossible(source);
      final isPermissionUsePossible = PermissionReader.mayUse(source);
      if (!ServiceReader.isServicePossible(source) &&
          !isInitializerPossible &&
          !isPreferencePossible &&
          !isPermissionUsePossible) {
        continue;
      }
      final result = await _context.currentSession.getResolvedLibrary(path);
      if (result is! ResolvedLibraryResult) continue;
      final relative = p.relative(path, from: _root);
      if (isPermissionUsePossible) {
        final found = PermissionReader.usesOf(unit: result.units.first.unit, file: relative);
        final saved = jsonDecode(jsonEncode(found.map((use) => use.toJson()).toList()));
        for (final json in saved as List<Object?>) {
          permissions.add(PermissionUse.fromJson(json! as Map<String, Object?>));
        }
      }
      if (isPreferencePossible) {
        final found = [
          for (final unit in result.units)
            ...PreferenceKeyReader.keysOf(
              library: result.element,
              unit: unit.unit,
              path: p.relative(unit.path, from: _root),
            ),
        ];
        final saved = jsonDecode(jsonEncode(found.map((preference) => preference.toJson()).toList()));
        for (final json in saved as List<Object?>) {
          preferences.add(PreferenceKeySpec.fromJson(json! as Map<String, Object?>));
        }
      }
      if (isInitializerPossible) {
        final found = initializerReader.initializersOf(library: result.element, path: relative);
        final saved = jsonDecode(jsonEncode(found.map((initializer) => initializer.toJson()).toList()));
        for (final json in saved as List<Object?>) {
          initializers.add(InitializerSpec.fromJson(json! as Map<String, Object?>));
        }
      }
      final read = reader.servicesOf(library: result.element, path: relative);
      final saved = jsonDecode(jsonEncode(read.map((service) => service.toJson()).toList()));
      for (final json in saved as List<Object?>) {
        services.add(ServiceSpec.fromJson(json! as Map<String, Object?>));
      }
    }
    services.sort((a, b) => a.className.compareTo(b.className));
    preferences.sort((a, b) => a.location.compareTo(b.location));
    return _ReadFiles(
      services: services,
      initializers: initializers,
      preferences: preferences,
      permissions: permissions,
    );
  }

  String _write({required String relative, required String content}) {
    final path = p.join(_root, relative);
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    _context.changeFile(path);
    return path;
  }

  Future<List<String>> _errorsOf(String path) async {
    final result = await _context.currentSession.getErrors(path);
    if (result is! ErrorsResult) return ['$path: $result'];
    return [
      for (final diagnostic in result.diagnostics)
        if (diagnostic.severity == Severity.error) '${p.basename(path)}:${diagnostic.offset}: ${diagnostic.message}',
    ];
  }
}

/// A service file of a scenario: the import of `service_core` and of
/// [imports], then [body].
String serviceFile({required String body, List<String> imports = const []}) => [
  "import 'package:fiber_services/fiber_services.dart';",
  for (final import in imports) "import '$import';",
  '',
  body,
].join('\n');

/// A service read as the contract [className], implemented by
/// `<className>Impl`, annotated with [annotation] (`isLazy: true`), which
/// receives the services of the types [needs] and whose body declares
/// [members].
///
/// Each type of [needs] becomes a field named after it, `_clock` for
/// `ClockService`, received positionally when it is alone and by name
/// otherwise. [parameters], when given, is written as the parameters of
/// the constructor instead, as a test of what the builder refuses.
String simpleService({
  required String className,
  String annotation = '',
  List<String> needs = const [],
  String? parameters,
  String members = '',
  List<String> imports = const [],
}) {
  final fields = needs.map(_fieldOf).toList();
  final written =
      parameters ??
      switch (fields) {
        [] => '',
        [final field] => 'this.$field',
        _ => '{${fields.map((field) => 'required this.$field').toList().join(', ')}}',
      };
  return serviceFile(
    body:
        '''
abstract interface class $className {}

@Service($annotation)
final class ${className}Impl extends ServiceImpl implements $className {
${[for (var index = 0; index < needs.length; index++) '  final ${needs[index]} ${fields[index]};\n'].join()}
  ${className}Impl($written);

  $members
}
''',
    imports: imports,
  );
}

/// The private field that holds a service of [type]: `_clock` for
/// `ClockService`, `_users` for `Repository<User>`.
String _fieldOf(String type) {
  final name = type.split('<').first.replaceAll('?', '');
  final short = name.endsWith('Service') && name != 'Service'
      ? name.substring(0, name.length - 'Service'.length)
      : name;
  return '_${short[0].toLowerCase()}${short.substring(1)}';
}

/// A library of scenario [scenario] that runs [body] against its generated
/// code, with [imports] of its own.
String usageOf({required String scenario, required String body, List<String> imports = const []}) => [
  "import 'package:app/$scenario/gen/services.g.dart';",
  for (final import in imports) "import '$import';",
  '',
  'Future<void> use() async {',
  body,
  '}',
].join('\n');
