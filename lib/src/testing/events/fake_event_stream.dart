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

import 'package:fiber_services/src/events/definition/event_name.dart';
import 'package:fiber_services/src/events/hub/event_hub.dart';
import 'package:flutter_test/flutter_test.dart';

/// The events of one `@Event` class [T], for a test:
/// `FakeEvents.<folders>.<event>`, generated in `lib/gen/fakes.g.dart`.
///
/// A test sends an event to the services that listen, without the service
/// that sends it, or records the events a service sent:
///
/// ```dart
/// FakeEvents.payments.paymentSucceeded.send(const PaymentSucceeded(orderId: 'o1', amountCents: 500));
///
/// final sent = FakeEvents.payments.paymentSucceeded.record();
/// await Services.payments.payment.pay(orderId: 'o1', amountCents: 500);
/// expect(sent.single.orderId, 'o1');
/// ```
///
/// Its first use in a test closes every listen of the events at the end of
/// the test, so a service created by hand leaves no listener to the next
/// one.
final class FakeEventStream<T extends Object> {
  /// Whether the end of the current test closes the listens already.
  static bool _isResetPlanned = false;

  /// The name of the event.
  final EventName name;

  /// The events of [T], named [name], which the generated `FakeEvents`
  /// creates.
  const FakeEventStream(this.name);

  /// Sends [event] to every service that listens, as its service would:
  /// held while the services start, like any event.
  void send(T event) {
    _resetAfterTest();
    EventHub.instance.send<T>(name: name, event: event);
  }

  /// A list that receives every event [T] sent from now on, until the end
  /// of the test.
  List<T> record() {
    _resetAfterTest();
    final sent = <T>[];
    EventHub.instance.listen<T>(name: name, onData: sent.add);
    return sent;
  }

  static void _resetAfterTest() {
    if (_isResetPlanned) return;
    _isResetPlanned = true;
    addTearDown(() async {
      _isResetPlanned = false;
      await EventHub.instance.reset();
    });
  }
}
