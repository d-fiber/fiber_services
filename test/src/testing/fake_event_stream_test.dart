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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';

final class _Paid {
  final String orderId;

  const _Paid(this.orderId);
}

const EventStream<_Paid> _paid = EventStream<_Paid>.internal(EventName('paid'));
const FakeEventStream<_Paid> _fakePaid = FakeEventStream<_Paid>(EventName('paid'));

void main() {
  group('a fake event stream', () {
    final heard = <String>[];

    test('sends to the services that listen', () {
      // Arrange
      _paid.listen((paid) => heard.add(paid.orderId));

      // Act
      _fakePaid.send(const _Paid('o1'));

      // Assert
      expect(heard, ['o1']);
    });

    test('closed the listens of the test before', () {
      // Act
      _fakePaid.send(const _Paid('o2'));

      // Assert
      expect(heard, ['o1']);
    });

    test('records what the services sent', () {
      // Arrange
      final sent = _fakePaid.record();

      // Act
      _paid.sendInternal(const _Paid('o3'));

      // Assert
      expect(sent.single.orderId, 'o3');
    });
  });
}
