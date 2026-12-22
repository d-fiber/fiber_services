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

/// The events of the app, as a service reads them through its `events`
/// getter.
///
/// The builder writes a member per `@Event` class, under the folders of its
/// file, as for `Services`: a service sends the events of its own file and
/// listens to those of any service.
///
/// ```dart
/// // lib/src/payments/payment_service.dart
/// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId, amountCents: amountCents));
///
/// // lib/src/orders/order_service.dart
/// events.payments.paymentSucceeded.listen((paymentSucceeded) => _paidOrders.add(paymentSucceeded.orderId));
/// ```
///
/// A file that sends or listens imports `package:<package>/gen/events/events.g.dart`,
/// which declares the folders, and a listener imports the file of the
/// event too.
final class EventsWriter {
  /// The events, as `ServiceImpl.events` gives them.
  const EventsWriter();
}
