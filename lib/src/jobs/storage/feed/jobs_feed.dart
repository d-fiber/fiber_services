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

import 'package:fiber_services/src/jobs/storage/feed/feed_listener.dart';
import 'package:flutter/foundation.dart';

/// Tells the reads that the jobs changed, once per burst of writes, so
/// that a burst of writes refreshes each read once.
@internal
final class JobsFeed {
  final Set<FeedListener> _listeners = {};
  bool _isScheduled = false;
  bool _isClosed = false;

  /// What runs when a first listener comes, so that the queue looks for
  /// the writes of another engine only while something follows the jobs.
  VoidCallback? onFollowed;

  /// Whether the queue was disposed, after which no read follows it.
  bool get isClosed => _isClosed;

  /// How many listeners the feed tells of the writes now.
  int get listenerCount => _listeners.length;

  /// Records a write, and tells the listeners in a microtask.
  void changed() {
    if (_isScheduled || _listeners.isEmpty || _isClosed) return;
    _isScheduled = true;
    scheduleMicrotask(_notify);
  }

  /// Starts telling [listener] of the writes, until [remove] or [close].
  void add(FeedListener listener) {
    final isFirst = _listeners.isEmpty;
    _listeners.add(listener);
    if (isFirst && !_isClosed) {
      onFollowed?.call();
    }
  }

  /// Stops telling [listener] of the writes.
  void remove(FeedListener listener) => _listeners.remove(listener);

  /// Tells every listener that the queue was disposed, and forgets them.
  void close() {
    _isClosed = true;
    final listeners = [..._listeners];
    _listeners.clear();
    for (final listener in listeners) {
      listener.close();
    }
  }

  void _notify() {
    _isScheduled = false;
    for (final listener in [..._listeners]) {
      listener.changed();
    }
  }
}
