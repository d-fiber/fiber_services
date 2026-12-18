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

import 'package:fiber_services/src/tooling/services/models/preference_key_spec.dart';
import 'package:source_gen/source_gen.dart';

/// Two preferences of the package kept under the same key, which would read
/// and overwrite each other's value.
final class SharedPreferenceKeyError extends InvalidGenerationSourceError {
  /// The error of [first] and [second], kept under the same key.
  SharedPreferenceKeyError({required PreferenceKeySpec first, required PreferenceKeySpec second})
    : super(
        'Two preferences are kept under the key "${first.key}": ${first.location} '
        'and ${second.location}. Each one would read and overwrite the value of '
        'the other: give one of them another key, or keep one preference and '
        'read it where the other was.',
      );
}

/// Throws a [SharedPreferenceKeyError] when two of [preferences] share a key.
void checkPreferenceKeys(List<PreferenceKeySpec> preferences) {
  final byKey = <String, PreferenceKeySpec>{};
  for (final preference in preferences) {
    if (byKey[preference.key] case final first?) {
      throw SharedPreferenceKeyError(first: first, second: preference);
    }
    byKey[preference.key] = preference;
  }
}
