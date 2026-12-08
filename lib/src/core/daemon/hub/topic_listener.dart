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

import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:flutter/foundation.dart';

/// Called by a `TopicHub` with the new [state] (`null` once nothing is
/// watched) and the mask of the topics that [changed].
@internal
typedef TopicsChanged = void Function(DeviceState? state, int changed);

/// One listener of a `TopicHub`: a part or a subscription, told about the
/// changes of the topics of its [mask].
///
/// The hub files it under each topic of [mask], so a change only walks the
/// listeners of the topics that changed.
@internal
final class TopicListener {
  /// Told about each change of a topic of [mask].
  final TopicsChanged onChanged;

  /// Told when the hub forgets every value, after an override is removed.
  final VoidCallback? onReset;

  /// The topics this listener follows, one bit per topic.
  int mask;

  /// The last change this listener was told about, so that a listener of
  /// several topics is told once per change.
  int lastChange = -1;

  /// A listener of the topics of [mask].
  TopicListener({required this.mask, required this.onChanged, this.onReset});
}
