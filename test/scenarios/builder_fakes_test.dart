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

/// A service file whose contract [contract] is implemented by an empty
/// `@Service` class, which stops at `noSuchMethod`, with [imports].
String _serviceOf({required String contract, required String body, List<String> imports = const []}) => serviceFile(
  body:
      '''
$body

@Service()
final class ${contract}Impl extends ServiceImpl implements $contract {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
''',
  imports: imports,
);

void main() {
  late ServiceFixture fixture;

  setUpAll(() async => fixture = await ServiceFixture.create());
  tearDownAll(() => fixture.dispose());

  group('fakes of the contracts', () {
    test('a contract gets a fake that takes each member by name, and it compiles', () async {
      // Arrange
      final files = {
        'counter_service.dart': _serviceOf(
          contract: 'CounterService',
          body: '''
abstract interface class CounterService {
  Observable<int> get count;

  Future<void> increment();
}
''',
        ),
      };
      final usage = usageOf(
        scenario: 'fake_counter',
        imports: ['package:app/fake_counter/gen/fakes.g.dart', 'package:fiber_services/fiber_services.dart'],
        body: '''
  final counter = FakeCounterService(
    count: const Observable.constant(3),
    increment: () async {},
  );
  await counter.increment();
  counter.count.value;
''',
      );

      // Act
      final outcome = await fixture.build(scenario: 'fake_counter', files: files, usage: usage);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.fakes, contains('final class FakeCounterService implements CounterService {'));
      expect(
        outcome.fakes,
        contains('FakeCounterService({Observable<int>? count, Future<void> Function()? increment})'),
      );
      expect(outcome.fakes, contains("FakeMemberMissingError(fake: 'FakeCounterService', member: 'increment')"));
      expect(outcome.fakes, contains("import 'package:fiber_services/fiber_services.dart' show Observable;"));
    });

    test('parameters, defaults, generic methods, setters and nullable getters are kept', () async {
      // Arrange
      final files = {
        'mode.dart': 'enum Mode { fast, slow }\n\nfinal class Task {\n  const Task();\n}\n',
        'board_service.dart': _serviceOf(
          contract: 'BoardService',
          imports: ['mode.dart'],
          body: '''
abstract interface class BoardService {
  String? get title;

  set limit(int value);

  Future<Task?> taskOf(String id);

  Future<void> load({bool isForced = false, Mode mode = Mode.fast, required int page});

  T read<T extends Object>(T fallback);
}
''',
        ),
      };
      final usage = usageOf(
        scenario: 'fake_board',
        imports: ['package:app/fake_board/gen/fakes.g.dart', 'package:app/fake_board/mode.dart'],
        body: '''
  final board = FakeBoardService(
    taskOf: (id) async => const Task(),
    load: ({isForced = false, mode = Mode.fast, required page}) async {},
    setLimit: (value) {},
  );
  board.title;
  board.limit = 3;
  await board.taskOf('a');
  await board.load(page: 1);
''',
      );

      // Act
      final outcome = await fixture.build(scenario: 'fake_board', files: files, usage: usage);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty, reason: '$outcome');
      expect(outcome.fakes, contains("import 'package:app/fake_board/mode.dart' show Mode, Task;"));
      expect(outcome.fakes, contains('String? get title => _title;'));
      expect(outcome.fakes, contains('{bool isForced = false, Mode mode = Mode.fast, required int page}'));
      expect(outcome.fakes, contains('T read<T extends Object>(T fallback) =>'));
    });

    test('a contract with a private member gets no fake', () async {
      // Arrange
      final files = {
        'secret_service.dart': _serviceOf(
          contract: 'SecretService',
          body: '''
abstract interface class SecretService {
  int get _hidden;
}
''',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'fake_private', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.fakes, isNull);
    });

    test('two types of the same name for the fakes stop the build with both libraries', () async {
      // Arrange
      final files = {
        'a/item.dart': 'final class Item {}\n',
        'b/item.dart': 'final class Item {}\n',
        'a/shelf_service.dart': _serviceOf(
          contract: 'ShelfService',
          imports: ['item.dart'],
          body: 'abstract interface class ShelfService {\n  Item get item;\n}\n',
        ),
        'b/cart_service.dart': _serviceOf(
          contract: 'CartService',
          imports: ['item.dart'],
          body: 'abstract interface class CartService {\n  Item get item;\n}\n',
        ),
      };

      // Act
      final outcome = await fixture.build(scenario: 'fake_names', files: files);

      // Assert
      expect(outcome.error, contains('lib/gen/fakes.g.dart'));
      expect(outcome.error, contains('package:app/fake_names/a/item.dart'));
      expect(outcome.error, contains('package:app/fake_names/b/item.dart'));
    });
  });
}
