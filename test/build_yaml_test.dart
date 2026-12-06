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

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

YamlMap _builders(String path) =>
    (loadYaml(File(path).readAsStringSync()) as YamlMap)['builders'] as YamlMap;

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
  test('each builder reuses the factory and the outputs of its package', () {
    // Arrange
    final services = _builders(
      '../../packages/services/service_core/build.yaml',
    );
    final tables = _builders('../../packages/data/database/build.yaml');
    final jobs = _builders('../../packages/services/jobs/build.yaml');
    final json = _builders('../../packages/gen/json/build.yaml');

    // Act
    final own = _builders('build.yaml');

    // Assert
    expect(
      own.keys,
      unorderedEquals([
        ...services.keys,
        ...tables.keys,
        ...jobs.keys,
        ...json.keys,
      ]),
    );
    _expectSameBuilders(own: own, source: services);
    _expectSameBuilders(own: own, source: tables);
    _expectSameBuilders(own: own, source: jobs);
    _expectSameBuilders(own: own, source: json);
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

  test('the registry of the jobs is written before the services', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final jobs = own['jobs'] as YamlMap;

    // Assert
    expect(jobs['runs_before'], ['fiber_services|locator']);
  });

  test('the models are written before the services are read', () {
    // Arrange
    final own = _builders('build.yaml');

    // Act
    final json = own['json'] as YamlMap;

    // Assert
    expect(json['runs_before'], ['fiber_services|services']);
  });
}
