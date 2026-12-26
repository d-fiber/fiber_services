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

import 'package:fiber_services/src/device/model/daemon_topic.dart';
import 'package:flutter/foundation.dart';

/// One part of the device the browser reports, with its own observers.
///
/// [refresh] reads it once, [follow] starts or stops its observers, and each
/// change goes to [onChanged].
@internal
abstract base class BrowserPart<T extends Object> {
  /// Told about each change of this part while it is followed.
  @protected
  final VoidCallback onChanged;

  /// A part that tells [onChanged] about each change while followed.
  BrowserPart(this.onChanged);

  /// The topic this part answers.
  DaemonTopic get topic;

  /// The last value of this part, `null` before the first one or when the
  /// browser cannot give it.
  T? get value;

  /// Reads the part again, for a one time read.
  Future<void> refresh();

  /// Starts the observers of this part when [isFollowed] is true, stops them
  /// otherwise. Does nothing when they already are in that state.
  void follow(bool isFollowed);
}
