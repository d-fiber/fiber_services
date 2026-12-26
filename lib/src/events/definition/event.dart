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

import 'package:meta/meta_meta.dart';

/// Marks a class as an event, which the service of its file sends and any
/// service listens to, under [name].
///
/// An event tells the other services that something happened, without the
/// service that sends it knowing who listens. It lives in the file of that
/// service, above its contract, and holds plain final fields, built with a
/// const constructor. Its file declares the part the build writes, below
/// its imports:
///
/// ```dart
/// part '../../gen/events/payments/payment_service.g.dart';
///
/// @Event('payment_succeeded')
/// final class PaymentSucceeded {
///   final String orderId;
///   final int amountCents;
///
///   const PaymentSucceeded({required this.orderId, required this.amountCents});
/// }
/// ```
///
/// The service of the file sends it, and any service listens to it, through
/// `events`, under the folders of the file:
///
/// ```dart
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId, amountCents: amountCents));
///
/// events.payments.paymentSucceeded.listen((paymentSucceeded) => _paidOrders.add(paymentSucceeded.orderId));
/// ```
///
/// [name] is lowercase letters, digits and underscores, starting with a
/// letter: the class in snake_case. It names the event in the logs and the
/// errors, and is unique in the app. Events live in memory only: nothing is
/// saved, and the app neither sends nor listens to them.
@Target({TargetKind.classType})
final class Event {
  /// The name of the event in the logs, such as `payment_succeeded`.
  final String name;

  /// Marks the class below as the event [name].
  const Event(this.name);
}
