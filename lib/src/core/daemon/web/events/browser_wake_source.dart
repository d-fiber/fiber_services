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

import 'package:fiber_services/src/core/daemon/source/event_source.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_event.dart';
import 'package:fiber_services/src/core/daemon/web/interop/browser_globals.dart';
import 'package:fiber_services/src/core/daemon/web/interop/js_page_transition_event.dart';
import 'package:flutter/foundation.dart';

/// The wake-ups of a page: restored from the back-forward cache, or resumed
/// after the browser froze it in the background.
@internal
final class BrowserWakeSource {
  late final JSFunction _pageShowListener = _onPageShow.toJS;
  late final JSFunction _resumeListener = _onResume.toJS;
  VoidCallback? _onEvent;

  /// A source of the wake-ups of this page.
  BrowserWakeSource();

  /// The wake-ups, while listened to.
  EventSource get events => _listen;

  Future<void> _listen(bool isListening, VoidCallback onEvent) async {
    if (isListening == (_onEvent != null)) return;
    if (isListening) {
      _onEvent = onEvent;
      browserWindow.addEventListener(
        event: BrowserEvent.pageShow,
        listener: _pageShowListener,
      );
      browserDocument.addEventListener(
        event: BrowserEvent.resume,
        listener: _resumeListener,
      );
      return;
    }
    _onEvent = null;
    browserWindow.removeEventListener(
      event: BrowserEvent.pageShow,
      listener: _pageShowListener,
    );
    browserDocument.removeEventListener(
      event: BrowserEvent.resume,
      listener: _resumeListener,
    );
  }

  void _onPageShow(JsPageTransitionEvent event) {
    if (event.persisted == true) _onEvent?.call();
  }

  void _onResume(JSAny? _) => _onEvent?.call();
}
