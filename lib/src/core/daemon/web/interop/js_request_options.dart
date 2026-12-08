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

import 'dart:js_interop';

import 'package:fiber_services/src/core/daemon/web/interop/js_abort_signal.dart';
import 'package:flutter/foundation.dart';

/// The options of a `fetch` request.
@internal
extension type JsRequestOptions._(JSObject _) implements JSObject {
  /// Options sending the request with [method] (`GET` when `null`), reading
  /// the cache of the browser as [cache] says, following redirects as
  /// [redirect] says, in [mode], cancelled by [signal].
  external factory JsRequestOptions({
    String? method,
    String? cache,
    String? redirect,
    String? mode,
    JsAbortSignal? signal,
  });

  /// A `HEAD` request to the server of the app that skips the cache and
  /// does not follow a redirect, so that a login page that intercepts it
  /// shows as an `opaqueredirect` answer.
  factory JsRequestOptions.sameOriginProbe(JsAbortSignal? signal) =>
      JsRequestOptions(
        method: 'HEAD',
        cache: 'no-store',
        redirect: 'manual',
        signal: signal,
      );

  /// A `GET` request to another server that skips the cache, without
  /// reading the answer: any answer proves the internet answers.
  factory JsRequestOptions.crossOriginProbe(JsAbortSignal? signal) =>
      JsRequestOptions(cache: 'no-store', mode: 'no-cors', signal: signal);
}
