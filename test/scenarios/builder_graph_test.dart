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
      final files = {'clock_service.dart': simpleService(className: 'ClockService')};

      // Act
      final outcome = await fixture.build(
        scenario: 'one',
        files: files,
        usage: usageOf(
          scenario: 'one',
          body:
              'await Services.initialize(); Services.clock; '
              'await Services.reset();',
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
            needs: [if (index.isOdd) 'S${index - 1}Service'],
            imports: [if (index.isOdd) '../f${(index - 1) % 30}/s${index - 1}_service.dart'],
          ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'many',
        files: files,
        usage: usageOf(scenario: 'many', body: 'Services.f29.s299; Services.f0.s0;'),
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
        'a_service.dart': simpleService(className: 'AService', needs: ['BService'], imports: ['b_service.dart']),
        'b_service.dart': simpleService(className: 'BService', needs: ['CService'], imports: ['c_service.dart']),
        'c_service.dart': simpleService(className: 'CService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'chain', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      final code = outcome.code!;
      expect(code.indexOf(r'final $c = CServiceImpl()'), lessThan(code.indexOf(r'final $b = BServiceImpl(')));
      expect(code.indexOf(r'final $b = BServiceImpl('), lessThan(code.indexOf(r'final $a = AServiceImpl(')));
    });

    test('a diamond creates the shared service once', () async {
      // Arrange
      final files = {
        'top_service.dart': simpleService(
          className: 'TopService',
          needs: ['LeftService', 'RightService'],
          imports: ['left_service.dart', 'right_service.dart'],
        ),
        'left_service.dart': simpleService(
          className: 'LeftService',
          needs: ['BottomService'],
          imports: ['bottom_service.dart'],
        ),
        'right_service.dart': simpleService(
          className: 'RightService',
          needs: ['BottomService'],
          imports: ['bottom_service.dart'],
        ),
        'bottom_service.dart': simpleService(className: 'BottomService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'diamond', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(RegExp(r'BottomServiceImpl\(\)').allMatches(outcome.code!), hasLength(1));
    });

    test('a cycle stops the build and names it', () async {
      // Arrange
      final files = {
        'a_service.dart': simpleService(className: 'AService', needs: ['BService'], imports: ['b_service.dart']),
        'b_service.dart': simpleService(className: 'BService', needs: ['AService'], imports: ['a_service.dart']),
      };

      // Act
      final outcome = await fixture.build(scenario: 'cycle', files: files);

      // Assert
      expect(outcome.error, contains('AServiceImpl needs BServiceImpl needs AServiceImpl'));
    });

    test('a service that needs itself stops the build', () async {
      // Arrange
      final files = {
        'self_service.dart': simpleService(className: 'SelfService', needs: ['SelfService']),
      };

      // Act
      final outcome = await fixture.build(scenario: 'self', files: files);

      // Assert
      expect(outcome.error, contains('SelfServiceImpl needs SelfServiceImpl'));
    });

    test('a cycle through a lazy service stops the build', () async {
      // Arrange
      final files = {
        'a_service.dart': simpleService(
          className: 'AService',
          annotation: 'isLazy: true',
          needs: ['BService'],
          imports: ['b_service.dart'],
        ),
        'b_service.dart': simpleService(className: 'BService', needs: ['AService'], imports: ['a_service.dart']),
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
        'api_service.dart': simpleService(className: 'ApiService', needs: ['Uri']),
      };

      // Act
      final outcome = await fixture.build(scenario: 'not_a_service', files: files);

      // Assert
      expect(outcome.error, contains('ApiServiceImpl needs a Uri (_uri)'));
    });

    test('an interface that no service implements stops the build', () async {
      // Arrange
      final files = {
        'store.dart': 'abstract interface class Store {}',
        'cart_service.dart': simpleService(className: 'CartService', needs: ['Store'], imports: ['store.dart']),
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

    test('an optional parameter, with a default value, is refused with the '
        'form to write', () async {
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
      expect(
        outcome.error,
        contains(
          "'ApiServiceImpl(String host)': a service receives only the services it needs, as 'this._host', "
          'required; move other values into a private constant of its file.',
        ),
      );
    });

    test('a parameter that is not a private field is refused', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'alarm_service.dart': simpleService(
          className: 'AlarmService',
          parameters: 'ClockService clock',
          imports: ['clock_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'plain_parameter', files: files);

      // Assert
      expect(outcome.error, contains("'AlarmServiceImpl(ClockService clock)'"));
      expect(outcome.error, contains("as 'this._clock', required"));
    });

    test('an optional service is refused', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'alarm_service.dart': simpleService(
          className: 'AlarmService',
          parameters: '[this._clock]',
          members: 'final ClockService? _clock;',
          imports: ['clock_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'optional_service', files: files);

      // Assert
      expect(outcome.error, contains("'AlarmServiceImpl(ClockService? _clock)'"));
    });

    test('one service is received by position and two or more by name, each '
        'from its slot', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'log_service.dart': simpleService(className: 'LogService'),
        'single_service.dart': simpleService(
          className: 'SingleService',
          needs: ['ClockService'],
          imports: ['clock_service.dart'],
        ),
        'named_service.dart': simpleService(
          className: 'NamedService',
          needs: ['ClockService', 'LogService'],
          imports: ['clock_service.dart', 'log_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'parameters', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains('SingleServiceImpl(_clock.service)'));
      expect(outcome.code, contains('NamedServiceImpl(clock: _clock.service, log: _log.service)'));
    });

    test('a dependency on a type of the same name from another library is '
        'refused with both libraries named', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService'),
        'other/clock_service.dart': 'final class ClockService {}',
        'alarm_service.dart': simpleService(
          className: 'AlarmService',
          needs: ['ClockService'],
          imports: ['other/clock_service.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'namesake_dependency', files: files);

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

abstract interface class CartService {}

@Service()
final class CartServiceImpl extends ServiceImpl implements CartService {}
''',
      };

      // Act
      final outcome = await fixture.build(scenario: 'part', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.services.single.className, 'CartServiceImpl');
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
          needs: ['Repository<User>'],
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
      expect(outcome.code, contains("import 'package:app/generic_interface/models/user.dart';"));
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

    test('a class without a public unnamed constructor stops the build', () async {
      // Arrange
      final files = {
        'clock_service.dart': serviceFile(
          body: '''
abstract interface class Clock {}

@Service()
final class ClockService extends ServiceImpl implements Clock {
  ClockService._();
  factory ClockService.system() => ClockService._();
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'no_constructor', files: files);

      // Assert
      expect(outcome.error, contains('needs a public unnamed constructor'));
    });

    test('a factory or const unnamed constructor creates the service', () async {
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
      final outcome = await fixture.build(scenario: 'constructors', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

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
        contains("'ClockService' is a service: write 'final class ClockService extends ServiceImpl implements Clock'."),
      );
    });

    test('a service without a contract is refused with the declaration to '
        'write', () async {
      // Arrange
      final files = {
        'clock_service.dart': serviceFile(
          body: '''
@Service()
final class ClockServiceImpl extends ServiceImpl {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'no_contract', files: files);

      // Assert
      expect(
        outcome.error,
        contains(
          "'ClockServiceImpl' implements no contract: declare 'abstract interface class ClockService {}' and "
          "write 'final class ClockServiceImpl extends ServiceImpl implements ClockService'.",
        ),
      );
    });

    test('a service with two interfaces is refused', () async {
      // Arrange
      final files = {
        'flag_service.dart': serviceFile(
          body: '''
abstract interface class FlagService {}

abstract interface class Resettable {}

@Service()
final class FlagServiceImpl extends ServiceImpl implements FlagService, Resettable {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'two_contracts', files: files);

      // Assert
      expect(
        outcome.error,
        contains(
          "'FlagServiceImpl' implements FlagService and Resettable: a service implements its contract only; "
          'move the members of Resettable into FlagService.',
        ),
      );
    });

    test('a contract that is not an abstract interface class is refused', () async {
      // Arrange
      final files = {
        'config_service.dart': serviceFile(
          body: '''
abstract class ConfigService {
  bool get isSet => true;
}

@Service()
final class ConfigServiceImpl extends ServiceImpl implements ConfigService {
  @override
  bool get isSet => false;
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'contract_shape', files: files);

      // Assert
      expect(
        outcome.error,
        contains(
          "'ConfigService' is the contract of 'ConfigServiceImpl': declare it 'abstract interface class "
          "ConfigService', with no member body.",
        ),
      );
    });

    test('a service that extends another class than ServiceImpl is refused', () async {
      // Arrange
      final files = {
        'config_service.dart': serviceFile(
          body: '''
abstract interface class ConfigService {}

abstract base class BaseConfig extends ServiceImpl {}

@Service()
final class ConfigServiceImpl extends BaseConfig implements ConfigService {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'indirect_impl', files: files);

      // Assert
      expect(
        outcome.error,
        contains("'ConfigServiceImpl' is a service: write 'final class ConfigServiceImpl extends ServiceImpl"),
      );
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
      expect(outcome.services.single.className, 'ClockServiceImpl');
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
            needs: ['ClockService'],
            imports: ['clock_service.dart'],
          ),
        },
      );

      // Act
      final outcome = await fixture.build(
        scenario: 'deleted',
        files: {'alarm_service.dart': simpleService(className: 'AlarmService')},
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
