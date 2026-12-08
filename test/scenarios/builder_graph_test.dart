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

import 'package:flutter_test/flutter_test.dart';

import 'support/service_fixture.dart';

void main() {
  late ServiceFixture fixture;

  setUpAll(() async => fixture = await ServiceFixture.create());
  tearDownAll(() => fixture.dispose());

  group('how many services', () {
    test('a folder without a service writes no file', () async {
      // Arrange
      final files = {'model.dart': 'final class Cart {}'};

      // Act
      final outcome = await fixture.build(scenario: 'none', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.code, isNull);
    });

    test('one service compiles and is read through its getter', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'one',
        files: files,
        usage: usageOf(
          scenario: 'one',
          body:
              'await Services.initialize(); Services.clock; '
              'await Services.dispose();',
        ),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.services.single.name, 'clock');
    });

    test('three hundred services in thirty folders compile', () async {
      // Arrange
      final files = {
        for (var index = 0; index < 300; index++)
          'f${index % 30}/s${index}_service.dart': simpleService(
            className: 'S${index}Service',
            parameters: index.isEven ? '' : 'S${index - 1}Service previous',
            imports: [
              if (index.isOdd)
                '../f${(index - 1) % 30}/s${index - 1}_service.dart',
            ],
          ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'many',
        files: files,
        usage: usageOf(
          scenario: 'many',
          body: 'Services.f29.s299; Services.f0.s0;',
        ),
      );

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.services, hasLength(300));
    });
  });

  group('dependencies', () {
    test('a chain is created from its end', () async {
      // Arrange
      final files = {
        'a_service.dart': simpleService(
          className: 'AService',
          parameters: 'BService b',
          imports: ['b_service.dart'],
        ),
        'b_service.dart': simpleService(
          className: 'BService',
          parameters: 'CService c',
          imports: ['c_service.dart'],
        ),
        'c_service.dart': simpleService(className: 'CService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'chain', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      final code = outcome.code!;
      expect(
        code.indexOf(r'final $c = CService()'),
        lessThan(code.indexOf(r'final $b = BService(')),
      );
      expect(
        code.indexOf(r'final $b = BService('),
        lessThan(code.indexOf(r'final $a = AService(')),
      );
    });

    test('a diamond creates the shared service once', () async {
      // Arrange
      final files = {
        'top_service.dart': simpleService(
          className: 'TopService',
          parameters: 'LeftService left, RightService right',
          imports: ['left_service.dart', 'right_service.dart'],
        ),
        'left_service.dart': simpleService(
          className: 'LeftService',
          parameters: 'BottomService bottom',
          imports: ['bottom_service.dart'],
        ),
        'right_service.dart': simpleService(
          className: 'RightService',
          parameters: 'BottomService bottom',
          imports: ['bottom_service.dart'],
        ),
        'bottom_service.dart': simpleService(className: 'BottomService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'diamond', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(
        RegExp(r'BottomService\(\)').allMatches(outcome.code!),
        hasLength(1),
      );
    });

    test('a cycle stops the build and names it', () async {
      // Arrange
      final files = {
        'a_service.dart': simpleService(
          className: 'AService',
          parameters: 'BService b',
          imports: ['b_service.dart'],
        ),
        'b_service.dart': simpleService(
          className: 'BService',
          parameters: 'AService a',
          imports: ['a_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'cycle', files: files);

      // Assert
      expect(outcome.error, contains('AService needs BService needs AService'));
    });

    test('a service that needs itself stops the build', () async {
      // Arrange
      final files = {
        'self_service.dart': simpleService(
          className: 'SelfService',
          parameters: 'SelfService? self',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'self', files: files);

      // Assert
      expect(outcome.error, contains('SelfService needs SelfService'));
    });

    test('a cycle through a lazy service stops the build', () async {
      // Arrange
      final files = {
        'a_service.dart': simpleService(
          className: 'AService',
          annotation: 'lazy: true',
          parameters: 'BService b',
          imports: ['b_service.dart'],
        ),
        'b_service.dart': simpleService(
          className: 'BService',
          parameters: 'AService a',
          imports: ['a_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'lazy_cycle', files: files);

      // Assert
      expect(outcome.error, contains('need each other'));
    });

    test('a required parameter of a type that is no service stops the '
        'build', () async {
      // Arrange
      final files = {
        'api_service.dart': simpleService(
          className: 'ApiService',
          parameters: 'Uri base',
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'not_a_service',
        files: files,
      );

      // Assert
      expect(outcome.error, contains('ApiService needs a Uri (base)'));
    });

    test('an interface that no service implements stops the build', () async {
      // Arrange
      final files = {
        'store.dart': 'abstract interface class Store {}',
        'cart_service.dart': simpleService(
          className: 'CartService',
          parameters: 'Store store',
          imports: ['store.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'no_impl', files: files);

      // Assert
      expect(outcome.error, contains('which no @Service gives'));
    });

    test('two implementations of one interface stop the build', () async {
      // Arrange
      final files = {
        'store.dart': 'abstract interface class Store {}',
        'disk_store.dart': serviceFile(
          body: '''
@Service()
final class DiskStore extends ServiceImpl implements Store {}
''',
          imports: ['store.dart'],
        ),
        'memory_store.dart': serviceFile(
          body: '''
@Service()
final class MemoryStore extends ServiceImpl implements Store {}
''',
          imports: ['store.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'two_impls', files: files);

      // Assert
      expect(outcome.error, contains('both registered as Store'));
    });

    test('an optional parameter of a type that is no service keeps its '
        'default value', () async {
      // Arrange
      final files = {
        'api_service.dart': simpleService(
          className: 'ApiService',
          parameters: "{String host = 'example.com', int? port}",
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'optional', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains(r'final $api = ApiService();'));
    });

    test('positional, named, optional and nullable parameters each receive '
        'their service', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'log_service.dart': simpleService(className: 'LogService'),
        'mixed_service.dart': simpleService(
          className: 'MixedService',
          parameters: 'ClockService clock, [LogService? log, int retries = 3]',
          imports: ['clock_service.dart', 'log_service.dart'],
        ),
        'named_service.dart': simpleService(
          className: 'NamedService',
          parameters: '{required ClockService clock, LogService? log}',
          imports: ['clock_service.dart', 'log_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'parameters', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(
        outcome.code,
        contains('MixedService(_clock.service, _log.service)'),
      );
      expect(
        outcome.code,
        contains('NamedService(clock: _clock.service, log: _log.service)'),
      );
    });

    test('a positional parameter no service fills ends the positional '
        'arguments', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'skip_service.dart': simpleService(
          className: 'SkipService',
          parameters: '[int retries = 3, ClockService? clock]',
          imports: ['clock_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'positional_gap',
        files: files,
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains(r'final $skip = SkipService();'));
    });

    test('a dependency on a type of the same name from another library is '
        'refused with both libraries named', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'other/clock_service.dart': 'final class ClockService {}',
        'alarm_service.dart': simpleService(
          className: 'AlarmService',
          parameters: 'ClockService clock',
          imports: ['other/clock_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'namesake_dependency',
        files: files,
      );

      // Assert
      expect(outcome.error, contains('other/clock_service.dart'));
      expect(outcome.error, contains('gives the ClockService of'));
    });
  });

  group('classes', () {
    test('a service declared in a part is found', () async {
      // Arrange
      final files = {
        'cart.dart':
            "import 'package:fiber_services/fiber_services.dart';"
            "\n\npart 'cart_service.dart';\n",
        'cart_service.dart': '''
part of 'cart.dart';

@Service()
final class CartService extends ServiceImpl {}
''',
      };

      // Act
      final outcome = await fixture.build(scenario: 'part', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.services.single.className, 'CartService');
    });

    test('a generic service stops the build', () async {
      // Arrange
      final files = {
        'cache_service.dart': serviceFile(
          body: '''
@Service()
final class CacheService<T> extends ServiceImpl {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'generic', files: files);

      // Assert
      expect(outcome.error, contains('CacheService is generic'));
    });

    test('a service read as a generic interface imports the libraries of '
        'its type arguments', () async {
      // Arrange
      final files = {
        'models/user.dart': 'final class User {}',
        'repository.dart': 'abstract interface class Repository<T> {}',
        'user_repository.dart': serviceFile(
          body: '''
@Service()
final class UserRepository extends ServiceImpl implements Repository<User> {}
''',
          imports: ['models/user.dart', 'repository.dart'],
        ),
        'profile_service.dart': simpleService(
          className: 'ProfileService',
          parameters: 'Repository<User> users',
          imports: ['models/user.dart', 'repository.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'generic_interface',
        files: files,
        usage: usageOf(
          scenario: 'generic_interface',
          body:
              'final Repository<User> users = Services.repository;'
              ' Services.register<Repository<User>>(service: UserRepository());',
          imports: [
            'package:app/generic_interface/models/user.dart',
            'package:app/generic_interface/repository.dart',
            'package:app/generic_interface/user_repository.dart',
          ],
        ),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(
        outcome.code,
        contains("import 'package:app/generic_interface/models/user.dart';"),
      );
    });

    test('a private class stops the build', () async {
      // Arrange
      final files = {
        'hidden.dart': serviceFile(
          body: '''
@Service()
final class _HiddenService extends ServiceImpl {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'private', files: files);

      // Assert
      expect(outcome.error, contains('_HiddenService is private'));
    });

    test('an abstract class stops the build', () async {
      // Arrange
      final files = {
        'base_service.dart': serviceFile(
          body: '''
@Service()
abstract class BaseService extends ServiceImpl {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'abstract', files: files);

      // Assert
      expect(outcome.error, contains('BaseService is abstract'));
    });

    test(
      'a class without a public unnamed constructor stops the build',
      () async {
        // Arrange
        final files = {
          'clock_service.dart': serviceFile(
            body: '''
@Service()
final class ClockService extends ServiceImpl {
  ClockService._();
  factory ClockService.system() => ClockService._();
}
''',
          ),
        };

        // Act
        final outcome = await fixture.build(
          scenario: 'no_constructor',
          files: files,
        );

        // Assert
        expect(outcome.error, contains('needs a public unnamed constructor'));
      },
    );

    test(
      'a factory or const unnamed constructor creates the service',
      () async {
        // Arrange
        final files = {
          'clock_service.dart': serviceFile(
            body: '''
@Service()
final class ClockService extends ServiceImpl {
  factory ClockService() => ClockService._();
  ClockService._();
}
''',
          ),
          'zone_service.dart': serviceFile(
            body: '''
@Service()
final class ZoneService extends ServiceImpl {
  const ZoneService();
}
''',
          ),
        };

        // Act
        final outcome = await fixture.build(
          scenario: 'constructors',
          files: files,
        );

        // Assert
        expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      },
    );

    test('a class that does not extend ServiceImpl stops the build with the '
        'declaration to write', () async {
      // Arrange
      final files = {
        'clock_service.dart': serviceFile(
          body: '''
abstract interface class Clock {}

@Service()
final class ClockService implements Clock {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'not_impl', files: files);

      // Assert
      expect(
        outcome.error,
        contains(
          'write `final class ClockService extends ServiceImpl implements '
          'Clock`',
        ),
      );
    });

    test('a class that implements ServiceImpl is read with its own init and '
        'dispose', () async {
      // Arrange
      final files = {
        'clock_service.dart': serviceFile(
          body: '''
@Service()
final class ClockService implements ServiceImpl {
  @override
  Future<void> init() async {}

  @override
  void dispose() {}

  @override
  LogWriter get logan => const LogWriter();

  @override
  AnalytikaWriter get analytika => const AnalytikaWriter();

  @override
  Daemon get daemon => Daemon.instance;
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'implements_impl',
        files: files,
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.services.single.hasInit, isTrue);
      expect(outcome.services.single.hasDispose, isTrue);
    });

    test('a file outside lib of the scenario root is never read', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'notes.txt': '@Service() final class NotDart {}',
      };

      // Act
      final outcome = await fixture.build(scenario: 'not_dart', files: files);

      // Assert
      expect(outcome.services.single.className, 'ClockService');
    });
  });

  group('rebuilds', () {
    test('a service deleted since the last build leaves the facade and the '
        'services that needed it stop the build', () async {
      // Arrange
      await fixture.build(
        scenario: 'deleted',
        files: {
          'clock_service.dart': simpleService(className: 'ClockService'),
          'alarm_service.dart': simpleService(
            className: 'AlarmService',
            parameters: 'ClockService clock',
            imports: ['clock_service.dart'],
          ),
        },
      );

      // Act
      final outcome = await fixture.build(
        scenario: 'deleted',
        files: {
          'alarm_service.dart': simpleService(
            className: 'AlarmService',
            parameters: 'Object? clock',
          ),
        },
        removed: ['clock_service.dart'],
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, isNot(contains('ClockService')));
    });

    test('a service renamed since the last build changes its getter', () async {
      // Arrange
      await fixture.build(
        scenario: 'renamed',
        files: {'clock_service.dart': simpleService(className: 'ClockService')},
      );

      // Act
      final outcome = await fixture.build(
        scenario: 'renamed',
        files: {'time_service.dart': simpleService(className: 'TimeService')},
        removed: ['clock_service.dart'],
        usage: usageOf(scenario: 'renamed', body: 'Services.time;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, isNot(contains('clock')));
    });
  });
}
