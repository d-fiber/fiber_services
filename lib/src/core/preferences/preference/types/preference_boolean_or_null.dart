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

import 'package:fiber_services/src/core/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/core/preferences/codecs/primitive_preference_codec.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_nullable.dart';

/// A `bool` kept between two launches that may be missing, `null` while
/// nothing is kept, for a question the user has not answered yet.
///
/// ```dart
/// static final notificationsAllowed =
///     PreferenceBooleanOrNull(key: 'notifications_allowed');
///
/// if (AppPreferences.notificationsAllowed.isNull) await askForNotifications();
/// await AppPreferences.notificationsAllowed.set(true);
/// ```
final class PreferenceBooleanOrNull extends PreferenceNullable<bool> {
  static const PreferenceCodec<bool> _codec = PrimitivePreferenceCodec<bool>();

  /// The `bool` kept under [key], `null` while nothing is, and kept
  /// encrypted when [encrypted] is `true`.
  PreferenceBooleanOrNull({required String key, bool encrypted = false})
    : super(key: key, codec: _codec, encrypted: encrypted);
}
