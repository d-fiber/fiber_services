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

import 'dart:async';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/events/hub/event_hub.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Paid {
  final String orderId;

  const _Paid(this.orderId);
}

final class _Shipped {
  final String orderId;

  const _Shipped(this.orderId);
}

const EventStream<_Paid> _paid = EventStream<_Paid>.internal(EventName('paid'));
const EventStream<_Shipped> _shipped = EventStream<_Shipped>.internal(EventName('shipped'));

void main() {
  setUp(() => EventHub.instance.isReportingToZone = false);

  tearDown(() async {
    EventHub.instance.isReportingToZone = true;
    await EventHub.instance.reset();
  });

  test('send reaches every listener, in the order they listened, before it returns', () {
    // Arrange
    final heard = <String>[];
    _paid.listen((paid) => heard.add('first ${paid.orderId}'));
    _paid.listen((paid) => heard.add('second ${paid.orderId}'));

    // Act
    _paid.sendInternal(const _Paid('o1'));

    // Assert
    expect(heard, ['first o1', 'second o1']);
  });

  test('an event sent by a listener is delivered after the one it listens to', () {
    // Arrange
    final heard = <String>[];
    _paid.listen((paid) {
      heard.add('paid ${paid.orderId}');
      _shipped.sendInternal(_Shipped(paid.orderId));
    });
    _paid.listen((paid) => heard.add('paid again ${paid.orderId}'));
    _shipped.listen((shipped) => heard.add('shipped ${shipped.orderId}'));

    // Act
    _paid.sendInternal(const _Paid('o1'));

    // Assert
    expect(heard, ['paid o1', 'paid again o1', 'shipped o1']);
  });

  test('held events are delivered in order on release', () {
    // Arrange
    final heard = <String>[];
    EventHub.instance.hold();
    _paid.sendInternal(const _Paid('o1'));
    _shipped.sendInternal(const _Shipped('o1'));
    _paid.listen((paid) => heard.add('paid ${paid.orderId}'));
    _shipped.listen((shipped) => heard.add('shipped ${shipped.orderId}'));

    // Act
    EventHub.instance.release();

    // Assert
    expect(heard, ['paid o1', 'shipped o1']);
  });

  test('a listener that throws leaves the others running', () {
    // Arrange
    final heard = <String>[];
    _paid.listen((paid) => throw StateError('broken'));
    _paid.listen((paid) => heard.add(paid.orderId));

    // Act
    _paid.sendInternal(const _Paid('o1'));

    // Assert
    expect(heard, ['o1']);
  });

  test('in debug, the error of a listener reaches the zone it listened in', () async {
    // Arrange
    EventHub.instance.isReportingToZone = true;
    final errors = <Object>[];
    runZonedGuarded(() => _paid.listen((paid) => throw StateError(paid.orderId)), (error, stackTrace) {
      errors.add(error);
    });

    // Act
    _paid.sendInternal(const _Paid('o1'));

    // Assert
    expect(errors.single, isA<StateError>());
  });

  test('the failed future of a listener reaches the zone too', () async {
    // Arrange
    EventHub.instance.isReportingToZone = true;
    final failed = Completer<Object>();
    runZonedGuarded(
      () => _paid.listen((paid) async => throw StateError(paid.orderId)),
      (error, stackTrace) => failed.complete(error),
    );

    // Act
    _paid.sendInternal(const _Paid('o1'));

    // Assert
    expect(await failed.future, isA<StateError>());
  });

  test('reset closes the listens and drops what is held', () async {
    // Arrange
    final heard = <String>[];
    var isDone = false;
    _paid.listen((paid) => heard.add(paid.orderId), onDone: () => isDone = true);
    EventHub.instance.hold();
    _paid.sendInternal(const _Paid('o1'));

    // Act
    await EventHub.instance.reset();
    _paid.sendInternal(const _Paid('o2'));

    // Assert
    expect(heard, isEmpty);
    expect(isDone, isTrue);
  });

  test('an event stream is a broadcast stream', () {
    // Assert
    expect(_paid.isBroadcast, isTrue);
    expect(_paid.name, const EventName('paid'));
  });
}
