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

/// One preference of the app and the key it is kept under, as the first
/// pass of the builder read it, so that the second pass finds two
/// preferences kept under the same key.
final class PreferenceKeySpec {
  /// The key the preference is kept under.
  final String key;

  /// Where the preference is declared, such as
  /// `lib/src/settings/theme_service.dart:12 (_themeMode)`.
  final String location;

  /// The preference kept under [key], declared at [location].
  const PreferenceKeySpec({required this.key, required this.location});

  /// A preference saved by [toJson].
  factory PreferenceKeySpec.fromJson(Map<String, Object?> json) =>
      PreferenceKeySpec(key: json['key'] as String? ?? '', location: json['location'] as String? ?? '');

  /// This preference, saved between the two passes of the builder.
  Map<String, Object?> toJson() => {'key': key, 'location': location};
}
