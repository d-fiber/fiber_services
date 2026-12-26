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

import 'package:fiber_services/src/preferences/codecs/date_time_preference_codec.dart';
import 'package:fiber_services/src/preferences/codecs/preference_codec.dart';
import 'package:fiber_services/src/preferences/preference/preference_nullable.dart';

/// A `DateTime` kept between two launches to the microsecond that may be
/// missing, `null` while nothing is kept, and read back in UTC.
///
/// Most dates kept are missing until something happens, such as the last
/// sync:
///
/// ```dart
/// final PreferenceDateTimeOrNull _lastSyncAt = PreferenceDateTimeOrNull(key: 'last_sync_at');
///
/// await _lastSyncAt.set(_clock.now());
/// _lastSyncAt.value; // in UTC
/// ```
final class PreferenceDateTimeOrNull extends PreferenceNullable<DateTime> {
  static const PreferenceCodec<DateTime> _codec = DateTimePreferenceCodec();

  /// The date kept under [key], `null` while nothing is.
  PreferenceDateTimeOrNull({required String key})
    : super(key: key, codec: _codec);

  /// The same preference as [PreferenceDateTimeOrNull.new], kept encrypted with
  /// a key of its own, so that it stays unreadable even to whoever can open the
  /// database. On the web it is kept in plain text, like the
  /// rest of the database.
  PreferenceDateTimeOrNull.encrypted({required String key})
    : super.encrypted(key: key, codec: _codec);

  @override
  DateTime? normalize(DateTime? value) => value?.toUtc();
}
