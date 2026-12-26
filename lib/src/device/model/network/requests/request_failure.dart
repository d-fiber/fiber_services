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

/// Why a request of the app failed, as given to `NetworkPart.report` in a
/// `RequestOutcome`.
///
/// Only [dns], [timeout] and [reset] say something about the network: three
/// of them in a row mark it degraded. An [httpStatus] proves the network
/// works, since a server answered.
enum RequestFailure {
  /// The name of the server could not be resolved.
  dns,

  /// The connection was refused.
  connect,

  /// The secure connection failed (a certificate a login page swapped in,
  /// for instance).
  tls,

  /// No answer in time.
  timeout,

  /// The connection was cut while in use.
  reset,

  /// The server answered with an error status.
  httpStatus;

  /// The failure an error thrown by an HTTP client stands for, `null` when
  /// the error says nothing about the network (a parsing error, a
  /// cancellation).
  ///
  /// It reads the messages of `dart:io` and of the browsers, so it works
  /// with `HttpClient`, `package:http` and any client built on them.
  ///
  /// ```dart
  /// } on Object catch (error) {
  ///   final failure = RequestFailure.of(error);
  /// }
  /// ```
  static RequestFailure? of(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('timeoutexception') || text.contains('timed out')) {
      return timeout;
    }
    if (text.contains('failed host lookup') ||
        text.contains('nodename nor servname') ||
        text.contains('name not resolved') ||
        text.contains('no address associated')) {
      return dns;
    }
    if (text.contains('handshake') || text.contains('certificate')) {
      return tls;
    }
    if (text.contains('connection reset') ||
        text.contains('broken pipe') ||
        text.contains('connection closed') ||
        text.contains('connection abort')) {
      return reset;
    }
    if (text.contains('connection refused') ||
        text.contains('network is unreachable') ||
        text.contains('failed to fetch') ||
        text.contains('xmlhttprequest error')) {
      return connect;
    }
    return null;
  }
}
