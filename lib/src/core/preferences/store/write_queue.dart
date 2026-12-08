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

import 'dart:async';

import 'package:meta/meta.dart';

/// A write of a preference, which completes with `false` when the storage
/// did not keep it.
typedef PreferenceWrite = Future<bool> Function();

/// The writes of the preferences, run one after the other in the order
/// they were asked for.
///
/// Without it, two `update((count) => count + 1)` started together would
/// both read the same value and count one.
@internal
final class WriteQueue {
  /// How many writes handed to [run] have not completed yet.
  int _pending = 0;

  /// The last write handed to [run].
  Future<void> _last = Future<void>.value();

  /// Runs [write] once the writes asked for before it completed, and
  /// completes as it does.
  ///
  /// With no write pending, it starts at once in the zone of its caller, so
  /// a widget test with fake time does not hang on it. A write asked for
  /// while [write] runs, such as a `set` inside the change of an `update`,
  /// waits for [write] to complete.
  Future<bool> run(PreferenceWrite write) {
    final previous = _last;
    final done = Completer<void>();
    _last = done.future;
    final isIdle = _pending == 0;
    _pending++;
    final result = isIdle ? Future.sync(write) : previous.then((_) => write());
    void complete() {
      _pending--;
      done.complete();
    }

    result.then<void>((_) => complete(), onError: (Object _) => complete());
    return result;
  }
}
