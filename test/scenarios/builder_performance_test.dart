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

import 'package:fiber_services/src/tooling/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/services/writing/services_writer.dart';
import 'package:flutter_test/flutter_test.dart';

ServiceSpec _service({required int index, required List<int> needs}) =>
    ServiceSpec(
      className: 'S${index}Service',
      libraryUri: 'package:app/s$index.dart',
      typeName: 'S${index}Service',
      typeLibraryUri: 'package:app/s$index.dart',
      references: [
        TypeReference(
          name: 'S${index}Service',
          libraryUri: 'package:app/s$index.dart',
        ),
      ],
      name: 's$index',
      folders: ['f${index % 40}'],
      isLazy: false,
      dependencies: [
        for (final needed in needs)
          DependencySpec(
            name: 's$needed',
            typeName: 'S${needed}Service',
            typeLibraryUri: 'package:app/s$needed.dart',
            isNamed: true,
            isRequired: true,
            isNullable: false,
          ),
      ],
      hasInit: index.isEven,
      hasDispose: index % 3 == 0,
    );

void main() {
  test('a thousand services that need one another are written within a '
      'generous budget', () {
    // Arrange
    final services = [
      for (var index = 0; index < 1000; index++)
        _service(
          index: index,
          needs: [if (index > 0) index - 1, if (index > 1) index ~/ 2],
        ),
    ];
    final watch = Stopwatch()..start();

    // Act
    final source = writeServices(services: services);

    // Assert
    watch.stop();
    expect(source, contains('S999Service get s999'));
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    printOnFailure('1000 services: ${watch.elapsedMilliseconds} ms');
  });

  test('a chain of five thousand services is sorted without running out of '
      'stack', () {
    // Arrange
    final services = [
      for (var index = 0; index < 5000; index++)
        _service(index: index, needs: [if (index > 0) index - 1]),
    ].reversed.toList();

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(
      source.indexOf(r'final $f0S0 = S0Service()'),
      lessThan(source.indexOf(r'final $f39S4999 = S4999Service(')),
    );
  });

  test('a thousand independent services start in one stage', () {
    // Arrange
    final services = [
      for (var index = 0; index < 1000; index++)
        _service(index: index, needs: const []),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(RegExp(r'await Future\.wait').allMatches(source), hasLength(1));
  });
}
