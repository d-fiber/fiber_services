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

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

YamlMap _yaml(String path) => loadYaml(File(path).readAsStringSync()) as YamlMap;

YamlMap _builders(String path) => _yaml(path)['builders'] as YamlMap;

YamlMap _buildersOf(String package) {
  final config = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, Object?>;
  final packages = (config['packages']! as List<Object?>).cast<Map<String, Object?>>();
  final entry = packages.firstWhere((candidate) => candidate['name'] == package);
  final root = Directory('.dart_tool').absolute.uri.resolve('${entry['rootUri']}/');
  return _builders(File.fromUri(root.resolve('build.yaml')).path);
}

void _expectSameBuilders({required YamlMap own, required YamlMap source}) {
  for (final name in source.keys) {
    final mine = own[name] as YamlMap;
    final theirs = source[name] as YamlMap;
    expect(mine['import'], theirs['import']);
    expect(mine['builder_factories'], theirs['builder_factories']);
    expect(mine['build_extensions'], theirs['build_extensions']);
    expect(mine['auto_apply'], 'dependents');
    expect(mine['build_to'], theirs['build_to']);
  }
}

void main() {
  test('the tables, the models, the log messages and the env classes reuse their builders', () {
    // Arrange
    final tables = _buildersOf('fiber_database');
    final json = _buildersOf('fiber_json');
    final log = _buildersOf('fiber_log');
    final env = _buildersOf('fiber_env');

    // Act
    final own = _builders('build.yaml');

    // Assert
    _expectSameBuilders(own: own, source: tables);
    _expectSameBuilders(own: own, source: json);
    _expectSameBuilders(own: own, source: log);
    _expectSameBuilders(own: own, source: env);
  });

  test('the services, the jobs, the analytics and the events are built by this package', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final names = <String>['jobs', 'analytika', 'events', 'services', 'locator'];

    // Assert
    expect(own.keys, unorderedEquals(<String>['tables', 'json', 'log', 'env', ...names]));
    for (final name in names) {
      final builder = own[name] as YamlMap;
      expect(builder['import'], 'package:fiber_services/builder.dart');
      expect(builder['auto_apply'], 'dependents');
    }
    expect((own['jobs'] as YamlMap)['builder_factories'], ['jobsBuilder']);
    expect((own['analytika'] as YamlMap)['builder_factories'], ['analytikaBuilder']);
    expect((own['events'] as YamlMap)['builder_factories'], ['eventsBuilder']);
    expect((own['services'] as YamlMap)['builder_factories'], ['serviceCollector']);
    expect((own['locator'] as YamlMap)['builder_factories'], ['servicesBuilder']);
  });

  test('the collector runs before the locator of this package', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final services = own['services'] as YamlMap;

    // Assert
    expect(services['runs_before'], ['fiber_services|locator']);
  });

  test('the tables are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final tables = own['tables'] as YamlMap;

    // Assert
    expect(tables['runs_before'], ['fiber_services|services']);
  });

  test('the parts of the jobs are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final jobs = own['jobs'] as YamlMap;

    // Assert
    expect(jobs['runs_before'], ['fiber_services|services', 'fiber_services|locator']);
  });

  test('the parts of the analytics are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final analytika = own['analytika'] as YamlMap;

    // Assert
    expect(analytika['runs_before'], ['fiber_services|services', 'fiber_services|locator']);
    expect(analytika['build_to'], 'source');
  });

  test('the models are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final json = own['json'] as YamlMap;

    // Assert
    expect(json['runs_before'], ['fiber_services|services']);
  });

  test('the jobs and the preferences keep a module of tables each', () {
    // Arrange
    final targets = _yaml('build.yaml')['targets'] as YamlMap;

    // Act
    final builders = (targets[r'$default'] as YamlMap)['builders'] as YamlMap;
    final tables = builders['fiber_database:tables'] as YamlMap;
    final modules = (tables['options'] as YamlMap)['modules'] as YamlMap;

    // Assert
    expect(modules, {'jobs': 'lib/src/jobs/', 'preferences': 'lib/src/preferences/'});
  });

  test('the models builder leaves the generated files of the tests', () {
    // Arrange
    final targets = _yaml('build.yaml')['targets'] as YamlMap;

    // Act
    final builders = (targets[r'$default'] as YamlMap)['builders'] as YamlMap;
    final json = builders['fiber_json:json'] as YamlMap;

    // Assert
    expect(json['enabled'], isFalse);
  });

  test('the log messages are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final log = own['log'] as YamlMap;

    // Assert
    expect(log['runs_before'], ['fiber_services|services']);
  });

  test('the builder of fiber_log leaves this package alone', () {
    // Arrange
    final targets = _yaml('build.yaml')['targets'] as YamlMap;

    // Act
    final builders = (targets[r'$default'] as YamlMap)['builders'] as YamlMap;
    final log = builders['fiber_log:log'] as YamlMap;

    // Assert
    expect(log['enabled'], isFalse);
  });

  test('the env classes are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final env = own['env'] as YamlMap;

    // Assert
    expect(env['runs_before'], ['fiber_services|services']);
  });

  test('the builder of fiber_env leaves this package alone', () {
    // Arrange
    final targets = _yaml('build.yaml')['targets'] as YamlMap;

    // Act
    final builders = (targets[r'$default'] as YamlMap)['builders'] as YamlMap;
    final env = builders['fiber_env:env'] as YamlMap;

    // Assert
    expect(env['enabled'], isFalse);
  });
}
