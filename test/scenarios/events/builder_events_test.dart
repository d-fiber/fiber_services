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

import '../../support/events/events_fixture.dart';

const String _paymentSucceeded = '''
@Event('payment_succeeded')
final class PaymentSucceeded {
  final String orderId;
  final int amountCents;

  const PaymentSucceeded({required this.orderId, required this.amountCents});
}
''';

void main() {
  late EventsFixture fixture;

  setUpAll(() async => fixture = await EventsFixture.create());
  tearDownAll(() => fixture.dispose());

  test('an event is written with its member, its send and its fake, and compiles', () async {
    // Arrange
    final payments = eventFile(
      scenario: 'payments',
      file: 'payment_service.dart',
      body:
          '''
$_paymentSucceeded
void pay(EventsWriter events) =>
    events.payments.paymentSucceeded.send(const PaymentSucceeded(orderId: 'o1', amountCents: 500));
''',
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'payments',
      files: {'payment_service.dart': payments},
      usage: '''
  events.payments.paymentSucceeded.listen((paymentSucceeded) => paymentSucceeded.orderId);
  FakeEvents.payments.paymentSucceeded.record();
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains("part of '../../../payments/payment_service.dart';"));
    expect(outcome.code, contains('extension PaymentsPaymentServiceEventsExtension on PaymentsEvents {'));
    expect(outcome.code, contains("const EventStream<PaymentSucceeded>.internal(EventName('payment_succeeded'))"));
    expect(outcome.code, contains('extension on EventStream<PaymentSucceeded> {'));
    expect(outcome.code, contains('PaymentsEvents get payments => const PaymentsEvents.internal();'));
    expect(outcome.code, contains('static FakePaymentsEvents get payments => const FakePaymentsEvents._();'));
  });

  test('another file listens to an event but cannot send it', () async {
    // Arrange
    final payments = eventFile(scenario: 'listen', file: 'payment_service.dart', body: _paymentSucceeded);

    // Act
    final outcome = await fixture.build(
      scenario: 'listen',
      files: {'payment_service.dart': payments},
      usage: "  events.listen.paymentSucceeded.send(const PaymentSucceeded(orderId: 'o1', amountCents: 1));",
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors.single, contains("'send' isn't defined for the type 'EventStream<PaymentSucceeded>'"));
  });

  test('a file without its part is refused with the line to write', () async {
    // Arrange
    final payments = eventFile(
      scenario: 'no_part',
      file: 'payment_service.dart',
      body: _paymentSucceeded,
      isPartDeclared: false,
    );

    // Act
    final outcome = await fixture.build(scenario: 'no_part', files: {'payment_service.dart': payments});

    // Assert
    expect(outcome.error, contains("add part '../gen/events/no_part/payment_service.g.dart';"));
  });

  test('a name that is not snake_case is refused', () async {
    // Arrange
    final payments = eventFile(
      scenario: 'camel',
      file: 'payment_service.dart',
      body: _paymentSucceeded.replaceFirst("'payment_succeeded'", "'paymentSucceeded'"),
    );

    // Act
    final outcome = await fixture.build(scenario: 'camel', files: {'payment_service.dart': payments});

    // Assert
    expect(outcome.error, contains("such as 'payment_succeeded'"));
  });

  test('a field that is not final is refused', () async {
    // Arrange
    final payments = eventFile(
      scenario: 'mutable',
      file: 'payment_service.dart',
      body: '''
@Event('payment_succeeded')
final class PaymentSucceeded {
  String orderId;

  PaymentSucceeded(this.orderId);
}
''',
    );

    // Act
    final outcome = await fixture.build(scenario: 'mutable', files: {'payment_service.dart': payments});

    // Assert
    expect(outcome.error, contains('has the field orderId, which is not final'));
  });

  test('two files of one folder giving one member are refused', () async {
    // Arrange
    final payments = eventFile(scenario: 'twice', file: 'payment_service.dart', body: _paymentSucceeded);
    final refunds = eventFile(
      scenario: 'twice',
      file: 'refund_service.dart',
      body: _paymentSucceeded.replaceFirst("'payment_succeeded'", "'refund_payment_succeeded'"),
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'twice',
      files: {'payment_service.dart': payments, 'refund_service.dart': refunds},
    );

    // Assert
    expect(outcome.error, contains('both give the member paymentSucceeded under events.twice'));
  });

  test('two events of one name in the app are refused', () async {
    // Arrange
    final payments = eventFile(scenario: 'same_name', file: 'payment_service.dart', body: _paymentSucceeded);
    final orders = eventFile(
      scenario: 'same_name',
      file: 'order_service.dart',
      body: _paymentSucceeded
          .replaceFirst('class PaymentSucceeded', 'class OrderPaid')
          .replaceFirst('const PaymentSucceeded(', 'const OrderPaid('),
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'same_name',
      files: {'payment_service.dart': payments, 'order_service.dart': orders},
    );

    // Assert
    expect(outcome.error, contains("are both named 'payment_succeeded'"));
  });
}
