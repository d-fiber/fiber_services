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

import 'package:flutter/foundation.dart';

/// The name of an event a browser object sends, `online` for instance.
///
/// Naming each event once keeps the name given to
/// `JsEventTarget.addEventListener` and the one given to
/// `JsEventTarget.removeEventListener` the same.
@internal
extension type const BrowserEvent._(String name) {
  /// The browser got a network.
  static const BrowserEvent online = BrowserEvent._('online');

  /// The browser lost its network.
  static const BrowserEvent offline = BrowserEvent._('offline');

  /// The tab was shown or hidden.
  static const BrowserEvent visibilityChange = BrowserEvent._(
    'visibilitychange',
  );

  /// The connection of the Network Information API changed.
  static const BrowserEvent change = BrowserEvent._('change');

  /// The page was shown, restored from the back-forward cache when the
  /// event says it persisted.
  static const BrowserEvent pageShow = BrowserEvent._('pageshow');

  /// The browser resumed a page it had frozen.
  static const BrowserEvent resume = BrowserEvent._('resume');
}
