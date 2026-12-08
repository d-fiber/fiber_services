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

import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:flutter/foundation.dart';

/// What the network monitor asks of the platform: where to send its check,
/// a new check now, or the end of the checks once the app proved the
/// network works.
@internal
abstract interface class NetworkControl {
  /// Sends the check of the platform to [url], `null` for its default.
  Future<void> setProbeUrl(Uri? url);

  /// Checks the network again now and answers with the verdict, `null`
  /// when the platform cannot tell.
  Future<DeviceNetwork?> revalidate();

  /// Tells the platform a request of the app succeeded while it said the
  /// network was degraded or waiting.
  Future<void> confirm();
}

/// The control of a platform without network checks, and of the tests.
@internal
final class SilentNetworkControl implements NetworkControl {
  /// A control that does nothing.
  const SilentNetworkControl();

  @override
  Future<void> setProbeUrl(Uri? url) async {}

  @override
  Future<DeviceNetwork?> revalidate() async => null;

  @override
  Future<void> confirm() async {}
}
