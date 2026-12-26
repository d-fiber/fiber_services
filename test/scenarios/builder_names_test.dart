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

  group('names of types', () {
    test('two services of the same class name in two libraries are refused '
        'with both libraries named', () async {
      // Arrange
      final files = {
        'a/api.dart': 'abstract interface class ApiA {}',
        'b/api.dart': 'abstract interface class ApiB {}',
        'a/api_impl.dart': serviceFile(
          body: '''
@Service()
final class ApiImpl extends ServiceImpl implements ApiA {}
''',
          imports: ['api.dart'],
        ),
        'b/api_impl.dart': serviceFile(
          body: '''
@Service()
final class ApiImpl extends ServiceImpl implements ApiB {}
''',
          imports: ['api.dart'],
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'same_class', files: files);

      // Assert
      expect(outcome.error, contains('ApiImpl'));
      expect(outcome.error, contains('package:app/same_class/a/api_impl.dart'));
      expect(outcome.error, contains('rename one of them'));
    });

    test('a service type named like a type of Flutter foundation compiles', () async {
      // Arrange
      final files = {
        'key.dart': serviceFile(
          body: '''
abstract interface class Key {}

@Service()
final class KeyImpl extends ServiceImpl implements Key {}
''',
        ),
        'listenable.dart': simpleService(className: 'Listenable'),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'foundation_names',
        files: files,
        usage: usageOf(scenario: 'foundation_names', body: 'Services.key; Services.listenable;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

    test('a service type named like a type the generated code writes is '
        'refused', () async {
      // Arrange
      final files = {'log_options.dart': simpleService(className: 'LogOptions')};

      // Act
      final outcome = await fixture.build(scenario: 'own_names', files: files);

      // Assert
      expect(outcome.error, contains('LogOptions'));
      expect(outcome.error, contains('package:fiber_services'));
    });

    test('a service type named like a facade class is refused', () async {
      // Arrange
      final files = {
        'app/app_services.dart': simpleService(className: 'AppServices'),
        'app/clock_service.dart': simpleService(className: 'ClockService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'facade_names', files: files);

      // Assert
      expect(outcome.error, contains('the generated code'));
    });

    test('a service read as a type exported by service_core, such as '
        'Daemon, is not refused when it is the same type', () async {
      // Arrange
      final files = {
        'clock_service.dart': simpleService(className: 'ClockService', members: 'Daemon get device => daemon;'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'exported_names', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });
  });

  group('names of getters and slots', () {
    test('a root service named scope compiles beside the scope of Services', () async {
      // Arrange
      final files = {'scope_service.dart': simpleService(className: 'ScopeService')};

      // Act
      final outcome = await fixture.build(
        scenario: 'scope_name',
        files: files,
        usage: usageOf(scenario: 'scope_name', body: 'Services.scope;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

    test('a root service named create compiles beside the creation of the '
        'services', () async {
      // Arrange
      final files = {'create_service.dart': simpleService(className: 'CreateService')};

      // Act
      final outcome = await fixture.build(
        scenario: 'create_name',
        files: files,
        usage: usageOf(scenario: 'create_name', body: 'Services.create;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

    test('two services whose folders and names give the same slot each get '
        'their own', () async {
      // Arrange
      final files = {
        'app_sync_request_service.dart': simpleService(className: 'AppSyncRequestService'),
        'app/sync/request_service.dart': serviceFile(
          body: '''
abstract interface class SyncRequest {}

@Service(name: 'request')
final class SyncRequestImpl extends ServiceImpl implements SyncRequest {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'slot_names',
        files: files,
        usage: usageOf(scenario: 'slot_names', body: 'Services.appSyncRequest; Services.app.sync.request;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains('_appSyncRequest2'));
    });

    test('two folders that give the same facade class are refused', () async {
      // Arrange
      final files = {
        'app_sync/request_service.dart': simpleService(className: 'RequestService'),
        'app/sync/clock_service.dart': simpleService(className: 'ClockService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'class_names', files: files);

      // Assert
      expect(
        outcome.error,
        contains(
          'The folders "app/sync" and "app_sync" would both name the class '
          'AppSyncServices',
        ),
      );
    });

    test('a folder named with a reserved word is refused with a message that '
        'says so', () async {
      // Arrange
      final files = {'class/clock_service.dart': simpleService(className: 'ClockService')};

      // Act
      final outcome = await fixture.build(scenario: 'reserved_folder', files: files);

      // Assert
      expect(outcome.error, contains('reserved word'));
    });

    test('a folder that starts with a digit is refused', () async {
      // Arrange
      final files = {'2fa/code_service.dart': simpleService(className: 'CodeService')};

      // Act
      final outcome = await fixture.build(scenario: 'digit_folder', files: files);

      // Assert
      expect(outcome.error, contains('starting with a letter'));
    });

    test('a kebab or snake case folder becomes a lowerCamelCase getter', () async {
      // Arrange
      final files = {
        'shop-cart/cart_service.dart': simpleService(className: 'CartService'),
        'user_profile/avatar_service.dart': simpleService(className: 'AvatarService'),
      };

      // Act
      final outcome = await fixture.build(
        scenario: 'folder_case',
        files: files,
        usage: usageOf(scenario: 'folder_case', body: 'Services.shopCart.cart; Services.userProfile.avatar;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

    test('a name that is a reserved word is refused', () async {
      // Arrange
      final files = {'clock_service.dart': simpleService(className: 'ClockService', annotation: "name: 'new'")};

      // Act
      final outcome = await fixture.build(scenario: 'reserved_name', files: files);

      // Assert
      expect(outcome.error, contains('is not a name of Dart'));
    });

    test('a name that is not in snake_case is refused with its snake_case form', () async {
      // Arrange
      final files = {'clock_service.dart': simpleService(className: 'ClockService', annotation: "name: 'wallClock'")};

      // Act
      final outcome = await fixture.build(scenario: 'camel_name', files: files);

      // Assert
      expect(outcome.error, contains('such as "wall_clock"'));
    });

    test('a name in snake_case gives its getter in lowerCamelCase', () async {
      // Arrange
      final files = {'clock_service.dart': simpleService(className: 'ClockService', annotation: "name: 'wall_clock'")};

      // Act
      final outcome = await fixture.build(
        scenario: 'snake_name',
        files: files,
        usage: usageOf(scenario: 'snake_name', body: 'Services.wallClock;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });

    test('a name that collides with a member of Services is refused', () async {
      // Arrange
      final files = {'reset_service.dart': simpleService(className: 'ResetService')};

      // Act
      final outcome = await fixture.build(scenario: 'member_name', files: files);

      // Assert
      expect(outcome.error, contains('Services.reset()'));
    });

    test('a name that collides with a member every object has is refused', () async {
      // Arrange
      final files = {'hash_service.dart': simpleService(className: 'HashService', annotation: "name: 'hash_code'")};

      // Act
      final outcome = await fixture.build(scenario: 'object_member', files: files);

      // Assert
      expect(outcome.error, contains('hashCode'));
    });

    test('a class named Service is read as service, not as an empty name', () async {
      // Arrange
      final files = {
        'service.dart': serviceFile(
          body: '''
abstract interface class AppService {}

@Service()
final class AppServiceImpl extends ServiceImpl implements AppService {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'service_suffix', files: files);

      // Assert
      expect(outcome.services.single.name, 'app');
    });
  });

  group('options', () {
    test('a lazy service with an initialize is refused', () async {
      // Arrange
      final files = {
        'cache_service.dart': simpleService(
          className: 'CacheService',
          annotation: 'isLazy: true',
          members: '@override\n  Future<void> initialize() async {}',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'lazy_initialize', files: files);

      // Assert
      expect(outcome.error, contains('cannot await its initialize()'));
    });

    test('an internal service with a name is refused', () async {
      // Arrange
      final files = {
        'client_service.dart': simpleService(className: 'ClientService', annotation: "isInternal: true, name: 'http'"),
      };

      // Act
      final outcome = await fixture.build(scenario: 'internal_name', files: files);

      // Assert
      expect(outcome.error, contains('remove name'));
    });

    test('an internal service has no getter', () async {
      // Arrange
      final files = {'client_service.dart': simpleService(className: 'ClientService', annotation: 'isInternal: true')};

      // Act
      final outcome = await fixture.build(
        scenario: 'internal_getter',
        files: files,
        usage: usageOf(scenario: 'internal_getter', body: 'Services.client;'),
      );

      // Assert
      expect(outcome.compileErrors.single, contains("named 'client'"));
    });

    test('the annotation behind an import prefix is read', () async {
      // Arrange
      final files = {
        'clock_service.dart': '''
import 'package:fiber_services/fiber_services.dart' as sp;

abstract interface class ClockService {}

@sp.Service()
final class ClockServiceImpl extends sp.ServiceImpl implements ClockService {}
''',
      };

      // Act
      final outcome = await fixture.build(scenario: 'prefix', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.services.single.className, 'ClockServiceImpl');
    });

    test('an annotation written through a constant of another library is not '
        'seen', () async {
      // Arrange
      final files = {
        'annotations.dart': serviceFile(body: 'const service = Service();'),
        'clock_service.dart': '''
import 'package:fiber_services/fiber_services.dart';

import 'annotations.dart';

@service
final class ClockService extends ServiceImpl {}
''',
      };

      // Act
      final outcome = await fixture.build(scenario: 'alias', files: files);

      // Assert
      expect(outcome.services, isEmpty);
    });

    test('the annotation on an enum is not read', () async {
      // Arrange
      final files = {
        'mode.dart': serviceFile(
          body: '''
@Service()
enum Mode { light, dark }
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'enum', files: files);

      // Assert
      expect(outcome.services, isEmpty);
    });

    test('a service outside the root of the facades stops the build', () async {
      // Arrange
      final files = {
        'features/cart_service.dart': simpleService(className: 'CartService'),
        'other/clock_service.dart': simpleService(className: 'ClockService'),
      };

      // Act
      final outcome = await fixture.build(scenario: 'outside', files: files, root: 'features');

      // Assert
      expect(outcome.error, contains('outside of the root of the facades'));
    });

    test('a service under the root is grouped from it', () async {
      // Arrange
      final files = {'features/cart/cart_service.dart': simpleService(className: 'CartService')};

      // Act
      final outcome = await fixture.build(
        scenario: 'inside',
        files: files,
        root: 'features',
        usage: usageOf(scenario: 'inside', body: 'Services.cart.cart;'),
      );

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    });
  });
}
