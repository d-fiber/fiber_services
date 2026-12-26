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

import 'dart:io';

import 'package:fiber_services/src/tooling/generators/analytika/analytika_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytika/analytika_fixture.dart';
import '../../support/analytika/generate_test_analytika.dart';

const String _payment = '''
enum PaymentMethod { card, wallet }

extension type const Cents(int value) {}

@Json()
final class Basket {
  final int items;
  final bool isGift;

  const Basket({required this.items, required this.isGift});

  Map<String, Object?> toJson() => {'items': items, 'is_gift': isGift};
}

@Analytics(tag: 'payment')
abstract final class PaymentAnalytics {
  @Track()
  void succeeded({required Cents amountCents, required PaymentMethod method, int? retries});

  @Track()
  void checkoutStarted({required Basket basket, PaymentMethod? method});

  @Track()
  void cancelled();
}
''';

String _group({required String members, String annotation = "@Analytics(tag: 'payment')"}) =>
    '''
enum PaymentMethod { card, wallet }

$annotation
abstract final class PaymentAnalytics {
$members
}
''';

void main() {
  late AnalytikaFixture fixture;

  setUpAll(() async => fixture = await AnalytikaFixture.create());
  tearDownAll(() => fixture.dispose());

  Future<String?> refusalOf({required String scenario, required String body}) async => (await fixture.build(
    scenario: scenario,
    files: {'payment_service.dart': analyticsFile(scenario: scenario, file: 'payment_service.dart', body: body)},
  )).error;

  test('a group is written with its getter, its tracks and their sent values, and compiles', () async {
    // Arrange
    final file = analyticsFile(scenario: 'payments', file: 'payment_service.dart', body: _payment);

    // Act
    final outcome = await fixture.build(
      scenario: 'payments',
      files: {'payment_service.dart': file},
      usage: '''
  analytika.payment.succeeded(amountCents: const Cents(300), method: PaymentMethod.card);
  analytika.payment.checkoutStarted(basket: const Basket(items: 2, isGift: false));
  analytika.payment.cancelled();
  final int count = analytika.payment.succeeded.count.value;
  final List<PaymentSucceededSent> sent = analytika.payment.succeeded.sent;
  final AnalytikaFunnel funnel = analytika.funnel(steps: [analytika.payment.checkoutStarted, analytika.payment.succeeded]);
  print([count, sent, funnel]);
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains("part of '../../../payments/payment_service.dart';"));
    expect(outcome.code, contains('extension PaymentAnalyticsExtension on AnalytikaGroups {'));
    expect(outcome.code, contains('PaymentAnalyticsTracks get payment => const PaymentAnalyticsTracks._();'));
    expect(outcome.code, contains("super(const AnalytikaEventName('payment_succeeded'))"));
    expect(outcome.code, contains("super(const AnalytikaEventName('payment_checkout_started'))"));
    expect(outcome.code, contains("'amount_cents': amountCents, 'method': method.name, 'retries': ?retries"));
    expect(outcome.code, contains(r"...basket.toJson().map((key, value) => MapEntry('basket_$key', value))"));
    expect(outcome.code, contains("'method': ?method?.name"));
    expect(outcome.code, contains('final class PaymentCancelledSent extends AnalytikaSent {'));
  });

  test('a file without a group writes nothing', () async {
    // Arrange
    const file = "import 'package:fiber_services/fiber_services.dart';\n\nfinal class Nothing {}\n";

    // Act
    final outcome = await fixture.build(scenario: 'empty', files: {'nothing.dart': file});

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.code, isNull);
  });

  test('a group reached by its name is written under that getter', () async {
    // Arrange
    final body = _group(
      members: '  @Track()\n  void paid({required int items});',
      annotation: "@Analytics(tag: 'payment', name: 'checkout_payment')",
    );
    final file = analyticsFile(scenario: 'named', file: 'payment_service.dart', body: body);

    // Act
    final outcome = await fixture.build(
      scenario: 'named',
      files: {'payment_service.dart': file},
      usage: '  analytika.checkoutPayment.paid(items: 1);',
    );

    // Assert
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains("AnalytikaEventName('payment_paid')"));
  });

  test('a file without the part is refused with the line to add', () async {
    // Arrange
    final file = analyticsFile(
      scenario: 'nopart',
      file: 'payment_service.dart',
      body: _group(members: '  @Track()\n  void paid();'),
      isPartDeclared: false,
    );

    // Act
    final outcome = await fixture.build(scenario: 'nopart', files: {'payment_service.dart': file});

    // Assert
    expect(outcome.error, contains("add part '../gen/analytika/nopart/payment_service.g.dart';"));
  });

  test('a group that is not abstract final is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'notfinal',
      body: "@Analytics(tag: 'payment')\nabstract class PaymentAnalytics {\n  @Track()\n  void paid();\n}\n",
    );

    // Assert
    expect(error, contains('is not abstract final'));
  });

  test('a tag that is not in snake_case is refused with a suggestion', () async {
    // Act
    final error = await refusalOf(
      scenario: 'camel',
      body: _group(members: '  @Track()\n  void paid();', annotation: "@Analytics(tag: 'checkoutPayment')"),
    );

    // Assert
    expect(error, contains("such as tag: 'checkout_payment'"));
  });

  test('a getter AnalytikaWriter already has is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'taken',
      body: _group(members: '  @Track()\n  void paid();', annotation: "@Analytics(tag: 'session')"),
    );

    // Assert
    expect(error, contains('which AnalytikaWriter already has'));
  });

  test('a method without @Track is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'notrack',
      body: _group(members: '  void paid();'),
    );

    // Assert
    expect(error, contains('is not annotated with @Track'));
  });

  test('a method that returns a value is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'returns',
      body: _group(members: '  @Track()\n  int paid();'),
    );

    // Assert
    expect(error, contains('returns int'));
  });

  test('a positional parameter is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'positional',
      body: _group(members: '  @Track()\n  void paid(int items);'),
    );

    // Assert
    expect(error, contains('takes items by position'));
  });

  test('a text is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'text',
      body: _group(members: '  @Track()\n  void paid({required String currency});'),
    );

    // Assert
    expect(error, contains('which holds a text'));
  });

  test('a name of personal data is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'personal',
      body: _group(members: '  @Track()\n  void paid({required int userAge});'),
    );

    // Assert
    expect(error, contains("holds 'user'"));
  });

  test('a Duration is refused with the int to take', () async {
    // Act
    final error = await refusalOf(
      scenario: 'duration',
      body: _group(members: '  @Track()\n  void paid({required Duration waited});'),
    );

    // Assert
    expect(error, contains('A Duration becomes an int whose name carries the unit'));
  });

  test('a member that is not an event is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'member',
      body: _group(members: '  @Track()\n  void paid();\n\n  int get total => 0;'),
    );

    // Assert
    expect(error, contains('declares total, which is not an analytics event'));
  });

  test('two groups of one tag in two files are refused', () async {
    // Arrange
    final first = analyticsFile(
      scenario: 'twice',
      file: 'payment_service.dart',
      body: _group(members: '  @Track()\n  void paid();'),
    );
    final second = analyticsFile(
      scenario: 'twice',
      file: 'refund_service.dart',
      body: "@Analytics(tag: 'payment')\nabstract final class RefundAnalytics {\n  @Track()\n  void sent();\n}\n",
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'twice',
      files: {'payment_service.dart': first, 'refund_service.dart': second},
    );

    // Assert
    expect(outcome.error, contains('give each group its own tag'));
  });

  test('the part of a file is written under gen/analytika, in the tree of the file', () {
    // Act
    final path = analytikaPartPath('lib/src/features/payments/payment_service.dart');

    // Assert
    expect(path, 'lib/gen/analytika/payments/payment_service.g.dart');
  });

  test('a group of a file that imports fiber_services behind a prefix is written with the prefix', () async {
    // Arrange
    const file = """
import 'package:fiber_services/fiber_services.dart' as services;

part '../gen/analytika/prefixed/payment_service.g.dart';

@services.Analytics(tag: 'payment')
abstract final class PaymentAnalytics {
  @services.Track()
  void paid({required int items});
}
""";

    // Act
    final outcome = await fixture.build(scenario: 'prefixed', files: {'payment_service.dart': file});

    // Assert
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('extension PaymentAnalyticsExtension on services.AnalytikaGroups {'));
  });

  test('a part declared elsewhere under gen/analytika is refused with the line to write', () async {
    // Arrange
    final body = _group(members: '  @Track()\n  void paid();');
    final file = [
      "import 'package:fiber_services/fiber_services.dart';",
      '',
      "part '../gen/analytika/other/payment_service.g.dart';",
      '',
      body,
    ].join('\n');

    // Act
    final outcome = await fixture.build(scenario: 'misplaced', files: {'payment_service.dart': file});

    // Assert
    expect(outcome.error, contains("replace it with part '../gen/analytika/misplaced/payment_service.g.dart';"));
  });

  test('two events of two files recorded under one name are refused', () async {
    // Arrange
    final first = analyticsFile(
      scenario: 'samename',
      file: 'payment_service.dart',
      body: "@Analytics(tag: 'payment_card')\nabstract final class PaymentAnalytics {\n  @Track()\n  void paid();\n}\n",
    );
    final second = analyticsFile(
      scenario: 'samename',
      file: 'refund_service.dart',
      body: "@Analytics(tag: 'payment')\nabstract final class RefundAnalytics {\n  @Track()\n  void cardPaid();\n}\n",
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'samename',
      files: {'payment_service.dart': first, 'refund_service.dart': second},
    );

    // Assert
    expect(outcome.error, contains('are both recorded as payment_card_paid'));
  });

  test('two events of one group recorded under one name are refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'twicegroup',
      body: _group(members: '  @Track()\n  void cardPaid();\n\n  @Track()\n  void card_paid();'),
    );

    // Assert
    expect(error, contains('has two events recorded as payment_card_paid'));
  });

  test('a class of the file named as a generated class is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'clash',
      body: '${_group(members: '  @Track()\n  void paid();')}\nfinal class PaymentPaidTrack {}\n',
    );

    // Assert
    expect(error, contains('gives the generated class PaymentPaidTrack, which its file already names'));
  });

  test('a name that is not in snake_case is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'badname',
      body: _group(members: '  @Track()\n  void paid();', annotation: "@Analytics(tag: 'payment', name: 'Checkout')"),
    );

    // Assert
    expect(error, contains("such as name: 'checkout'"));
  });

  test('a getter that is a reserved word is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'reserved',
      body: _group(members: '  @Track()\n  void paid();', annotation: "@Analytics(tag: 'switch')"),
    );

    // Assert
    expect(error, contains('which is a reserved word of Dart'));
  });

  test('an event named after a member of AnalytikaTrack is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'member',
      body: _group(members: '  @Track()\n  void count();'),
    );

    // Assert
    expect(error, contains('has the name of a member of AnalytikaTrack'));
  });

  test('an extension type over an enum is refused with the enum to take', () async {
    // Act
    final error = await refusalOf(
      scenario: 'overenum',
      body:
          '${_group(members: '  @Track()\n  void paid({required Method method});')}\nextension type const Method(PaymentMethod value) {}\n',
    );

    // Assert
    expect(error, contains('an extension type over an enum: take the enum itself'));
  });

  test('a model with a field of personal data is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'modelpersonal',
      body:
          '${_group(members: '  @Track()\n  void paid({required Basket basket});')}\n'
          '@Json()\nfinal class Basket {\n  final int userAge;\n\n  const Basket({required this.userAge});\n}\n',
    );

    // Assert
    expect(error, contains("whose field userAge holds 'user'"));
  });

  test('a model with a field an event cannot keep is refused', () async {
    // Act
    final error = await refusalOf(
      scenario: 'modelfield',
      body:
          '${_group(members: '  @Track()\n  void paid({required Basket basket});')}\n'
          '@Json()\nfinal class Basket {\n  final List<int> items;\n\n  const Basket({required this.items});\n}\n',
    );

    // Assert
    expect(error, contains('whose field items is a List<int>'));
  });

  test('the builder writes the parts of lib and test under gen/analytika', () {
    // Act
    final extensions = const AnalytikaBuilder().buildExtensions;

    // Assert
    expect(extensions['^lib/src/{{}}.dart'], ['lib/gen/analytika/{{}}.g.dart']);
    expect(extensions['^test/{{}}.dart'], ['test/gen/analytika/{{}}.g.dart']);
  });

  test('the parts of the groups of the tests are up to date', () async {
    // Act
    final generated = await generateTestAnalytika();

    // Assert
    expect(generated, isNotEmpty);
    for (final MapEntry(key: path, value: part) in generated.entries) {
      expect(File(path).readAsStringSync(), part, reason: path);
    }
  });
}
