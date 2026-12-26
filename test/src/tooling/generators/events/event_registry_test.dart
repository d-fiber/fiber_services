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

import 'package:fiber_services/src/tooling/generators/events/models/event_spec.dart';
import 'package:fiber_services/src/tooling/generators/events/writing/event_registry_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/fakes_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/generated_name_error.dart';
import 'package:flutter_test/flutter_test.dart';

EventSpec _event({
  required String className,
  String name = 'paid',
  List<String> folders = const ['payments'],
  String library = 'package:app/src/payments/payment_service.dart',
}) => EventSpec(
  name: name,
  className: className,
  libraryUri: library,
  path: 'lib/src/${folders.join('/')}/payment_service.dart',
  folders: folders,
);

void main() {
  test('a spec is saved and read back as it was', () {
    // Arrange
    final spec = _event(className: 'PaymentSucceeded', name: 'payment_succeeded', folders: ['payments', 'cards']);

    // Act
    final read = EventSpec.fromJson(spec.toJson());

    // Assert
    expect(read.toJson(), spec.toJson());
    expect(read.memberName, 'paymentSucceeded');
    expect(read.location, 'PaymentSucceeded of lib/src/payments/cards/payment_service.dart');
    expect(eventMemberNameOf(''), '');
  });

  test('the folders of the events come with their parents, sorted', () {
    // Arrange
    final events = [
      _event(className: 'CardAdded', folders: ['payments', 'cards']),
      _event(className: 'OrderPaid', name: 'order_paid', folders: ['orders']),
    ];

    // Act
    final paths = eventFolderPaths(events);

    // Assert
    expect(paths, [
      ['orders'],
      ['payments'],
      ['payments', 'cards'],
    ]);
    expect(eventFolderClassOf(['payments', 'cards']), 'PaymentsCardsEvents');
  });

  test('the registry leads through the subfolders', () {
    // Arrange
    final events = [
      _event(className: 'CardAdded', folders: ['payments', 'cards']),
    ];

    // Act
    final registry = writeEventRegistry(events);

    // Assert
    expect(registry, contains('PaymentsEvents get payments => const PaymentsEvents.internal();'));
    expect(registry, contains('PaymentsCardsEvents get cards => const PaymentsCardsEvents.internal();'));
  });

  test('an event named like a subfolder of its folder is refused', () {
    // Arrange
    final events = [
      _event(className: 'Cards'),
      _event(className: 'CardAdded', name: 'card_added', folders: ['payments', 'cards']),
    ];

    // Act
    void check() => checkEventRegistry(events: events, classNames: const []);

    // Assert
    expect(check, throwsA(isA<EventRegistryError>().having((error) => error.message, 'message', contains('folder'))));
  });

  test('a folder class named like a class of the package is refused', () {
    // Arrange
    final events = [_event(className: 'PaymentSucceeded')];

    // Act
    void check() => checkEventRegistry(events: events, classNames: const ['PaymentsEvents']);

    // Assert
    expect(check, throwsA(isA<EventRegistryError>()));
  });

  test('the fakes lead to the events of every folder, the top level included', () {
    // Arrange
    final events = [
      _event(className: 'CardAdded', folders: ['payments', 'cards']),
      _event(className: 'AppOpened', name: 'app_opened', folders: const [], library: 'package:app/src/app.dart'),
    ];

    // Act
    final fakes = writeFakes(services: const [], events: events) ?? '';

    // Assert
    expect(fakes, contains('static FakePaymentsEvents get payments => const FakePaymentsEvents._();'));
    expect(fakes, contains('FakePaymentsCardsEvents get cards => const FakePaymentsCardsEvents._();'));
    expect(fakes, contains('static FakeEventStream<AppOpened> get appOpened => const FakeEventStream<AppOpened>('));
    expect(fakes, contains("import 'package:fiber_services/testing.dart' show FakeEventStream;"));
  });

  test('two events of one class name in the fakes are refused', () {
    // Arrange
    final events = [
      _event(className: 'Paid'),
      _event(className: 'Paid', name: 'order_paid', folders: ['orders'], library: 'package:app/src/orders/o.dart'),
    ];

    // Act
    String? write() => writeFakes(services: const [], events: events);

    // Assert
    expect(write, throwsA(isA<SharedFakeTypeNameError>()));
  });

  test('without services nor events there are no fakes', () {
    // Act
    final fakes = writeFakes(services: const []);

    // Assert
    expect(fakes, isNull);
  });
}
