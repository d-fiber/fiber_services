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

import 'package:fiber_services/src/device/model/network/requests/request_failure.dart';
import 'package:fiber_services/src/device/model/network/requests/request_outcome.dart';
import 'package:flutter/foundation.dart';

/// Notices a network that stopped answering, from the requests of the app,
/// long before the system does.
///
/// [threshold] requests in a row that time out, are cut, or cannot resolve
/// their server mark the network stalled. A request that got an answer,
/// even an error status, proves the network works and clears it. A refused
/// connection or a failed secure connection says nothing about the network
/// and counts neither way.
///
/// ```dart
/// final stalls = StallDetector();
/// stalls.add(timeout);
/// stalls.add(timeout);
/// stalls.add(timeout);
/// stalls.isStalled; // true
/// ```
@internal
final class StallDetector {
  /// How many failures in a row mark the network stalled.
  static const int threshold = 3;
  int _failures = 0;

  /// Whether the last [threshold] requests or more failed on the network.
  bool get isStalled => _failures >= threshold;

  /// Counts [outcome].
  void add(RequestOutcome outcome) {
    switch (outcome.failure) {
      case null || RequestFailure.httpStatus:
        _failures = 0;
      case RequestFailure.dns || RequestFailure.timeout || RequestFailure.reset:
        _failures++;
      case RequestFailure.connect || RequestFailure.tls:
        break;
    }
  }

  /// Forgets the failures: the network changed, or a check said it works.
  void clear() => _failures = 0;
}
