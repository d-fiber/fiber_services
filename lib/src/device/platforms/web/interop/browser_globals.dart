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

import 'package:fiber_services/src/device/platforms/web/interop/js_document.dart';
import 'package:fiber_services/src/device/platforms/web/interop/js_event_target.dart';
import 'package:fiber_services/src/device/platforms/web/interop/js_navigator.dart';
import 'package:fiber_services/src/device/platforms/web/interop/js_request_options.dart';
import 'package:fiber_services/src/device/platforms/web/interop/js_response.dart';
import 'package:flutter/foundation.dart';

/// The `navigator` object of the browser.
@internal
@JS('navigator')
external JsNavigator get browserNavigator;

/// The `window` object of the browser, as an event target.
@internal
@JS('window')
external JsEventTarget get browserWindow;

/// The `document` object of the browser.
@internal
@JS('document')
external JsDocument get browserDocument;

/// Sends a request to [url], like the `fetch` function of the browser.
@internal
@JS('fetch')
external JSPromise<JsResponse> browserFetch(String url, [JsRequestOptions? options]);
