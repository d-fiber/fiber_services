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

import 'package:fiber_services/src/tooling/services/graph/service_graph.dart';
import 'package:fiber_services/src/tooling/services/graph/service_graph_error.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/service_specs.dart';

void main() {
  test('each service comes after the services it needs', () {
    // Arrange
    final sync = serviceSpec(
      className: 'Sync',
      dependencies: [needs(name: 'network', type: 'Network')],
    );
    final network = serviceSpec(className: 'Network');

    // Act
    final graph = ServiceGraph([sync, network]);

    // Assert
    expect(graph.creationOrder, [network, sync]);
  });

  test('a smaller order comes first, the dependencies kept in place within '
      'one order', () {
    // Arrange
    final late = serviceSpec(className: 'Late', order: 1);
    final reporter = serviceSpec(
      className: 'Reporter',
      order: -1,
      dependencies: [needs(name: 'clock', type: 'Clock')],
    );
    final clock = serviceSpec(className: 'Clock', order: -1);

    // Act
    final graph = ServiceGraph([late, reporter, clock]);

    // Assert
    expect(graph.creationOrder, [clock, reporter, late]);
  });

  test('the services that do not need each other share a stage, and a new '
      'order starts a new one', () {
    // Arrange
    final first = serviceSpec(className: 'First', order: -1);
    final alpha = serviceSpec(className: 'Alpha');
    final beta = serviceSpec(className: 'Beta');
    final gamma = serviceSpec(
      className: 'Gamma',
      dependencies: [needs(name: 'alpha', type: 'Alpha')],
    );

    // Act
    final graph = ServiceGraph([first, alpha, beta, gamma]);

    // Assert
    expect(graph.stages, [
      [first],
      [alpha, beta],
      [gamma],
    ]);
  });

  test('a lazy service starts in no stage, and what it needs is started '
      'before its reader', () {
    // Arrange
    final clock = serviceSpec(className: 'Clock');
    final cache = serviceSpec(
      className: 'Cache',
      isLazy: true,
      dependencies: [needs(name: 'clock', type: 'Clock')],
    );
    final screen = serviceSpec(
      className: 'Screen',
      dependencies: [needs(name: 'cache', type: 'Cache')],
    );

    // Act
    final graph = ServiceGraph([screen, cache, clock]);

    // Assert
    expect(graph.stages, [
      [clock],
      [screen],
    ]);
  });

  group('refuses', () {
    test('two services read as the same type', () {
      // Arrange
      final services = [
        serviceSpec(className: 'MemoryStore', typeName: 'Store'),
        serviceSpec(className: 'DiskStore', typeName: 'Store'),
      ];

      // Act
      ServiceGraph build() => ServiceGraph(services);

      // Assert
      expect(build, throwsA(isA<SharedServiceTypeError>()));
    });

    test('a required parameter that no service fills', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'Cart',
          dependencies: [needs(name: 'store', type: 'Store')],
        ),
      ];

      // Act
      ServiceGraph build() => ServiceGraph(services);

      // Assert
      expect(build, throwsA(isA<MissingDependencyError>()));
    });

    test('services that need each other, naming the cycle', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'A',
          dependencies: [needs(name: 'b', type: 'B')],
        ),
        serviceSpec(
          className: 'B',
          dependencies: [needs(name: 'a', type: 'A')],
        ),
      ];

      // Act
      ServiceGraph build() => ServiceGraph(services);

      // Assert
      expect(
        build,
        throwsA(
          isA<DependencyCycleError>().having(
            (error) => error.message,
            'message',
            contains('A needs B needs A'),
          ),
        ),
      );
    });

    test('an internal lazy service that no service needs', () {
      // Arrange
      final services = [
        serviceSpec(className: 'Client', isLazy: true, isInternal: true),
      ];

      // Act
      ServiceGraph build() => ServiceGraph(services);

      // Assert
      expect(build, throwsA(isA<UnreachableInternalServiceError>()));
    });

    test('a service of a smaller order than a service it needs', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'Reporter',
          order: -1,
          dependencies: [needs(name: 'clock', type: 'Clock')],
        ),
        serviceSpec(className: 'Clock'),
      ];

      // Act
      ServiceGraph build() => ServiceGraph(services);

      // Assert
      expect(build, throwsA(isA<StartOrderConflictError>()));
    });
  });
}
