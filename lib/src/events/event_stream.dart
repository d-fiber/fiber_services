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

import 'package:fiber_services/src/events/definition/event_name.dart';
import 'package:fiber_services/src/events/hub/event_hub.dart';

/// The events of one `@Event` class [T]: `events.<folders>.<event>`,
/// written by the builder.
///
/// Any service listens to it, as to any stream, once from its `initialize()`:
///
/// ```dart
/// @override
/// Future<void> initialize() async => listenToPaymentSucceeded();
///
/// extension on OrderServiceImpl {
///   void listenToPaymentSucceeded() =>
///       events.payments.paymentSucceeded.listen((paymentSucceeded) => _paidOrders.add(paymentSucceeded.orderId));
/// }
/// ```
///
/// The service of the file of [T] alone sends it, with the `send` the
/// builder writes for that file:
///
/// ```dart
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId, amountCents: amountCents));
/// ```
///
/// `send` returns once every listener ran, in the order they listened. An
/// event sent by a listener is delivered after the one it listens to, still
/// before the first `send` returns. A listener that throws is logged and
/// the others still run; in a debug build, and so in a test, the error is
/// also thrown where the listener listened. While the services start, the
/// events are held, and delivered in order once every service ran its
/// `initialize()`. The listens are closed when the services stop, as between two
/// tests.
final class EventStream<T extends Object> extends Stream<T> {
  /// The name of the event, which the logs and the errors give.
  final EventName name;

  /// For generated code: the events of [T], named [name], which the
  /// builder writes in the part of the file of [T].
  const EventStream.internal(this.name);

  @override
  bool get isBroadcast => true;

  @override
  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => EventHub.instance.listen<T>(name: name, onData: onData, onDone: onDone);

  /// For generated code: sends [event] to every listener, called by the
  /// `send` the builder
  /// writes for the file of [T] alone.
  void sendInternal(T event) => EventHub.instance.send<T>(name: name, event: event);
}
