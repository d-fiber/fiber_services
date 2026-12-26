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

import 'package:fiber_services/src/jobs/execution/engine/current_engine.dart';
import 'package:fiber_services/src/jobs/storage/feed/feed_listener.dart';
import 'package:meta/meta.dart';

/// An event each time the jobs change, until `Jobs.dispose()` ends the
/// stream. It ends at once when the queue is not started.
@internal
Stream<void> readChanges() => Stream<void>.multi((controller) {
  final feed = CurrentEngine.value?.store.feed;
  if (feed == null || feed.isClosed) {
    controller.closeSync();
    return;
  }
  final listener = _ReadChangesListener(controller);
  feed.add(listener);
  controller.onCancel = () => feed.remove(listener);
});

final class _ReadChangesListener implements FeedListener {
  final MultiStreamController<void> _controller;

  _ReadChangesListener(this._controller);

  @override
  void changed() => _controller.addSync(null);

  @override
  void close() => _controller.closeSync();
}
