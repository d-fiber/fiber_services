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

/// The first build of a run resolves Flutter and fiber_services, which
/// takes longer than the default 30 seconds on a busy machine.
@Timeout(Duration(seconds: 90))
library;

import 'package:flutter_test/flutter_test.dart';

import 'support/service_fixture.dart';

/// An `init.dart` that imports `fiber_services` and [imports], then [body].
String _initFile({required String body, List<String> imports = const []}) => serviceFile(body: body, imports: imports);

void main() {
  late ServiceFixture fixture;

  setUpAll(() async => fixture = await ServiceFixture.create());
  tearDownAll(() => fixture.dispose());

  group('calls', () {
    test('the functions run first, in the order of the file, the async ones awaited', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'init.dart': _initFile(
          body: '''
@Initialize()
void setDefaultLocale() {}

@Initialize()
Future<void> warmUpCache() async {}

@Initialize()
void registerHandlers() {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'init_order', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      final code = outcome.code!;
      final locale = code.indexOf(r'call: $init.setDefaultLocale,');
      final cache = code.indexOf(r'call: () async => $init.warmUpCache(),');
      final handlers = code.indexOf(r'call: $init.registerHandlers,');
      expect(locale, greaterThan(code.indexOf('static Future<void> _create() async {')));
      expect(cache, greaterThan(locale));
      expect(handlers, greaterThan(cache));
      expect(code.indexOf(r'final $clock = ClockServiceImpl()'), greaterThan(handlers));
      expect(code, contains(r"import 'package:app/init_order/init.dart' as $init;"));
    });

    test('a package with functions and no service still gets its file', () async {
      // Arrange
      final files = {'init.dart': _initFile(body: '@Initialize()\nvoid setDefaultLocale() {}\n')};

      // Act
      final outcome = await fixture.build(
        scenario: 'init_alone',
        files: files,
        usage: usageOf(scenario: 'init_alone', body: 'await Services.initialize(); await Services.reset();'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains(r'call: $init.setDefaultLocale,'));
    });

    test('an init.dart without an annotated function changes nothing', () async {
      // Arrange
      final service = {'clock_service.dart': simpleService(className: 'ClockService')};
      final before = await fixture.build(scenario: 'init_none', files: service);

      // Act
      final after = await fixture.build(
        scenario: 'init_none',
        files: {'init.dart': _initFile(body: 'void setDefaultLocale() {}\n')},
      );

      // Assert
      expect(after.error, isNull);
      expect(after.code, before.code);
      expect(after.code, isNot(contains(r'$init')));
    });

    test('a function reads a constant of a .env file', () async {
      // Arrange
      final files = {
        'configuration.dart': r'''
import 'package:fiber_services/fiber_services.dart';

part 'gen/env/configuration.g.dart';

@Env(path: '.env')
abstract final class Configuration {
  @EnvKey('API_URL')
  static const String apiUrl = _$Configuration.apiUrl;
}
''',
        'gen/env/configuration.g.dart': r'''
part of '../../configuration.dart';

abstract final class _$Configuration {
  static const String apiUrl = 'https://api.example.com';
}
''',
        'init.dart': _initFile(
          imports: ['configuration.dart'],
          body: '''
Uri? apiBase;

@Initialize()
void readApiUrl() => apiBase = Uri.parse(Configuration.apiUrl);
''',
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'init_env',
        files: files,
        usage: usageOf(scenario: 'init_env', body: 'await Services.initialize();'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains(r'$init.readApiUrl'));
    });
  });

  group('refusals', () {
    final signatures = <String, String>{
      'private': '@Initialize()\nvoid _setUp() {}\n',
      'parameter': '@Initialize()\nvoid setUp(String locale) {}\n',
      'optional_parameter': '@Initialize()\nvoid setUp([String locale = "fr"]) {}\n',
      'type_parameter': '@Initialize()\nvoid setUp<T>() {}\n',
      'future_int': '@Initialize()\nFuture<int> setUp() async => 1;\n',
      'future_or': "import 'dart:async';\n@Initialize()\nFutureOr<void> setUp() {}\n",
      'nullable_future': '@Initialize()\nFuture<void>? setUp() => null;\n',
      'void_async': '@Initialize()\nvoid setUp() async {}\n',
      'generator': '@Initialize()\nIterable<void> setUp() sync* {}\n',
    };
    final reasons = <String, String>{
      'private': 'is private',
      'parameter': 'has parameters',
      'optional_parameter': 'has parameters',
      'type_parameter': 'has type parameters',
      'future_int': 'returns Future<int>',
      'future_or': 'returns FutureOr<void>',
      'nullable_future': 'returns Future<void>?',
      'void_async': 'returns void from an async body',
      'generator': 'is a generator',
    };
    for (final MapEntry(key: name, value: body) in signatures.entries) {
      test('a function that ${name.replaceAll('_', ' ')} stops the build', () async {
        // Arrange
        final files = {'init.dart': _initFile(body: body)};

        // Act
        final outcome = await fixture.build(scenario: 'refused_$name', files: files);

        // Assert
        expect(outcome.error, contains('@Initialize goes on a public function without parameter'));
        expect(outcome.error, contains(reasons[name]));
      });
    }

    test('the annotation in another file stops the build', () async {
      // Arrange
      final files = {
        'setup.dart': _initFile(body: '@Initialize()\nvoid setDefaultLocale() {}\n'),
        'init.dart': _initFile(body: '@Initialize()\nvoid registerHandlers() {}\n'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'misplaced_file', files: files);

      // Assert
      expect(outcome.error, contains('@Initialize goes on a top-level function of lib/misplaced_file/init.dart'));
      expect(outcome.error, contains('setDefaultLocale of lib/misplaced_file/setup.dart'));
    });

    test('the annotation on a method stops the build', () async {
      // Arrange
      final files = {
        'init.dart': _initFile(
          body: '''
abstract final class Setup {
  @Initialize()
  static void setDefaultLocale() {}
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'misplaced_method', files: files);

      // Assert
      expect(outcome.error, contains('move setDefaultLocale'));
    });
  });

  group('keys of the preferences', () {
    test('two preferences under the same key stop the build and name both', () async {
      // Arrange
      final files = {
        'theme_service.dart': simpleService(
          className: 'ThemeService',
          members: "final PreferenceBoolean _isDark = PreferenceBoolean(key: 'is_dark');",
        ),
        'init.dart': _initFile(
          body: '''
final PreferenceBoolean _darkMode = PreferenceBoolean(key: 'is_dark');

@Initialize()
Future<void> forceLight() => _darkMode.set(false);
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'shared_key', files: files);

      // Assert
      expect(
        outcome.error,
        "lib/shared_key/theme_service.dart:10 (_isDark): 'is_dark' is already the key of '_darkMode' in "
        'lib/shared_key/init.dart:3: give each preference its own key.',
      );
    });

    test('preferences under different keys, and a key of something else, go through', () async {
      // Arrange
      final files = {
        'theme_service.dart': simpleService(
          className: 'ThemeService',
          members: '''
final PreferenceBoolean _isDark = PreferenceBoolean(key: 'is_dark');
final Map<String, String> _labels = Map.of({'key': 'is_dark'});
''',
        ),
        'init.dart': _initFile(
          body: '''
final PreferenceIntOrNull _launches = PreferenceIntOrNull('launches');

@Initialize()
Future<void> countLaunch() => _launches.set(1);
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'distinct_keys', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

    test('a key that is not a string literal stops the build', () async {
      // Arrange
      final files = {
        'theme_service.dart': simpleService(
          className: 'ThemeService',
          members: '''
static const String _key = 'is_dark';
final PreferenceBoolean _isDark = PreferenceBoolean(key: _key);
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'constant_key', files: files);

      // Assert
      expect(
        outcome.error,
        contains("The key of a preference is a string literal, so the build reads it: write key: '<snake_case>'."),
      );
    });

    test('a key that is not in snake_case stops the build with the key to '
        'write', () async {
      // Arrange
      final files = {
        'sync_service.dart': simpleService(
          className: 'SyncService',
          members: "final PreferenceBoolean _isAutoSync = PreferenceBoolean(key: 'autoSync');",
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'camel_key', files: files);

      // Assert
      expect(
        outcome.error,
        contains(
          "'autoSync' is not a preference key: write 'auto_sync' (snake_case, with an optional 'init.' prefix).",
        ),
      );
    });

    test('a key with the init. prefix goes through', () async {
      // Arrange
      final files = {
        'init.dart': _initFile(
          body: '''
final PreferenceBoolean _isFirstLaunch = PreferenceBoolean(key: 'init.is_first_launch');

@Initialize()
Future<void> markLaunch() => _isFirstLaunch.set(false);
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'init_key', files: files);

      // Assert
      expect(outcome.error, isNull);
    });

    test('a preference declared in a part shares the keys of the package', () async {
      // Arrange
      final files = {
        'theme_service.dart': simpleService(
          className: 'ThemeService',
          members: "final PreferenceBoolean _isDark = PreferenceBoolean(key: 'is_dark');",
        ),
        'settings.dart': "import 'package:fiber_services/fiber_services.dart';\n\npart 'settings_values.dart';\n",
        'settings_values.dart': '''
part of 'settings.dart';

final PreferenceBoolean _isNight = PreferenceBoolean(key: 'is_dark');
''',
      };

      // Act
      final outcome = await fixture.build(scenario: 'part_key', files: files);

      // Assert
      expect(outcome.error, contains("'is_dark' is already the key of"));
      expect(outcome.error, contains('settings_values.dart'));
    });
  });

  group('models of the object preferences', () {
    String model({required String name, bool isFromJsonDeclared = true}) => [
      'final class $name {',
      '  const $name();',
      '',
      if (isFromJsonDeclared) '  factory $name.fromJson(Object? json) => const $name();',
      '',
      '  Map<String, Object?> toJson() => const {};',
      '}',
    ].join('\n');

    test('each model is registered before the preferences load, and the file compiles', () async {
      // Arrange
      final files = {
        'cost.dart': model(name: 'Cost'),
        'session.dart': model(name: 'Session'),
        'budget_service.dart': simpleService(className: 'BudgetService', imports: ['cost.dart', 'session.dart'])
            .replaceFirst(
              'abstract interface class',
              "final PreferenceObject<Cost> _budget = PreferenceObject(key: 'budget', defaultValue: const Cost());\n"
                  "final PreferenceObjectOrNull<Session> _session = PreferenceObjectOrNull('session');\n\n"
                  'abstract interface class',
            ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'object_models', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains(r"import 'package:app/object_models/cost.dart' as $model0;"));
      expect(outcome.code, contains(r'registerPreferenceObjectCodec<$model0.Cost>('));
      expect(outcome.code, contains(r'fromJson: $model1.Session.fromJson,'));
    });

    test('two models of the same name in two libraries are both registered', () async {
      // Arrange
      final files = {
        'a/cost.dart': model(name: 'Cost'),
        'b/cost.dart': model(name: 'Cost'),
        'budget_service.dart': simpleService(className: 'BudgetService', imports: ['a/cost.dart', 'b/cost.dart'])
            .replaceFirst(
              "import 'a/cost.dart';\nimport 'b/cost.dart';",
              "import 'a/cost.dart' as a;\nimport 'b/cost.dart' as b;",
            )
            .replaceFirst(
              'abstract interface class',
              "final PreferenceObject<a.Cost> _first = PreferenceObject(key: 'first', defaultValue: const a.Cost());\n"
                  "final PreferenceObject<b.Cost> _second = PreferenceObject(key: 'second', defaultValue: const b.Cost());\n\n"
                  'abstract interface class',
            ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'same_model_name', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains(r'registerPreferenceObjectCodec<$model0.Cost>('));
      expect(outcome.code, contains(r'registerPreferenceObjectCodec<$model1.Cost>('));
    });

    test('a model without its own JSON stops the build with the model to write', () async {
      // Arrange
      final files = {
        'cost.dart': model(name: 'Cost', isFromJsonDeclared: false),
        'budget_service.dart': simpleService(className: 'BudgetService', imports: ['cost.dart']).replaceFirst(
          'abstract interface class',
          "final PreferenceObject<Cost> _budget = PreferenceObject(key: 'budget', defaultValue: const Cost());\n\n"
              'abstract interface class',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'model_without_json', files: files);

      // Assert
      expect(outcome.error, contains("'Cost' keeps no JSON of its own"));
      expect(outcome.error, contains('@Json()'));
      expect(outcome.error, contains(r'factory Cost.fromJson(Object? json) => _$CostFromJson(json);'));
      expect(outcome.error, contains(r'Map<String, Object?> toJson() => _$CostToJson(this);'));
    });
  });
}
