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

const String _contract = '''
abstract interface class CartService {
  Observable<int> get count;

  set limit(int value);

  Future<int> load({bool isForced = false});

  int total(int tax);

  Stream<int> changes();

  void clear();
}
''';

void main() {
  late ServiceFixture fixture;

  setUpAll(() async => fixture = await ServiceFixture.create());
  tearDownAll(() => fixture.dispose());

  group('traced services', () {
    test('each sync and future method is timed, the others passed through, and it compiles', () async {
      // Arrange
      final files = {
        'cart_service.dart': serviceFile(
          body:
              '''
$_contract
@Service()
final class CartServiceImpl extends ServiceImpl implements CartService {
  @override
  Observable<int> get count => const Observable.constant(0);

  @override
  set limit(int value) {}

  @override
  Future<int> load({bool isForced = false}) async => 1;

  @override
  int total(int tax) => tax;

  @override
  Stream<int> changes() => const Stream.empty();

  @override
  void clear() {}

  @override
  Future<void> initialize() async {}
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'traced_cart', files: files);

      // Assert
      final traced = outcome.traced!;
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(traced, contains('final class TracedCartService implements CartService {'));
      expect(traced, contains("ChronoMember(service: 'CartService', method: 'load')"));
      expect(traced, contains('Future<int> load({bool isForced = false}) => Chrono.instance.timeFuture('));
      expect(traced, contains('call: () => _service.load(isForced: isForced),'));
      expect(traced, contains('Chrono.instance.timeCall(member: _totalMember, call: () => _service.total(tax))'));
      expect(traced, contains('Stream<int> changes() => _service.changes();'));
      expect(traced, contains('Observable<int> get count => _service.count;'));
      expect(traced, contains('set limit(int value) => _service.limit = value;'));
      expect(traced, isNot(contains('_countMember')));
      expect(outcome.code, contains(r'service: TracedCartService($cart),'));
      expect(outcome.code, contains("const ChronoMember(service: 'CartService', method: 'initialize')"));
    });

    test('a service with isTraced: false and a service with no contract are not wrapped', () async {
      // Arrange
      final files = {
        'cart_service.dart': serviceFile(
          body:
              '''
$_contract
@Service(isTraced: false)
final class CartServiceImpl extends ServiceImpl implements CartService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

@Service()
final class ClockService extends ServiceImpl {}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'traced_off', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.traced, isNull);
      expect(outcome.code, isNot(contains('Traced')));
    });

    test('a lazy traced service is created inside its traced class', () async {
      // Arrange
      final files = {
        'cart_service.dart': serviceFile(
          body:
              '''
$_contract
@Service(isLazy: true)
final class CartServiceImpl extends ServiceImpl implements CartService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'traced_lazy', files: files);

      // Assert
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.code, contains('_cart.setLazy(create: () => CartServiceImpl(), wrap: TracedCartService.new);'));
    });

    test('a default the service gives and its contract does not stops the build', () async {
      // Arrange
      final files = {
        'cart_service.dart': serviceFile(
          body: '''
abstract interface class CartService {
  Future<int> load({bool isForced});
}

@Service()
final class CartServiceImpl extends ServiceImpl implements CartService {
  @override
  Future<int> load({bool isForced = true}) async => 1;
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'traced_default', files: files);

      // Assert
      expect(outcome.error, contains('CartServiceImpl.load gives isForced the default true, its contract none'));
      expect(outcome.error, contains('@Service(isTraced: false)'));
    });
  });
}
