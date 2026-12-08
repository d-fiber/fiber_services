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

/// How a value of a preference becomes JSON to be kept, and comes back.
///
/// Each typed preference has its own, so an app only writes one for a type
/// the typed preferences do not cover, most often through
/// `PreferenceObject`, which takes the `toJson` and the `fromJson` of the
/// type.
///
/// ```dart
/// final class ProfileCodec implements PreferenceCodec<Profile> {
///   const ProfileCodec();
///
///   @override
///   Object? encode(Profile value) => value.toJson();
///
///   @override
///   Profile decode(Object json) =>
///       Profile.fromJson(json as Map<String, Object?>);
/// }
/// ```
abstract interface class PreferenceCodec<T> {
  /// [value] as a JSON value: a `bool`, a number, a `String`, a `List` or a
  /// `Map` of them.
  Object? encode(T value);

  /// The value [json] holds, as read back from what [encode] gave.
  ///
  /// Throws when [json] holds no [T], such as a value written by an older
  /// version of the app; the preference then gives its default value.
  T decode(Object json);
}
