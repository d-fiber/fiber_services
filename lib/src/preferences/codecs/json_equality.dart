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

import 'package:meta/meta.dart';

/// Whether [a] and [b], made of maps, lists, texts, numbers, booleans and
/// `null` as JSON is, give the same JSON text, or `null` when one of them
/// holds something else, such as an object `jsonEncode` turns into JSON
/// through its `toJson`, which only the texts can tell.
///
/// It compares them in place rather than writing both texts, so that a
/// list of a thousand texts is compared without building two strings. The
/// keys of two maps must come in the same order, and an `int` never equals
/// a `double`, since `1` and `1.0` are two JSON texts, and `-0.0` never
/// equals `0.0`, since a value set to `-0.0` must read back as `-0.0`.
@internal
bool? isSameJson({required Object? a, required Object? b}) {
  if (a is String && b is String) return a == b;
  if (a is int && b is int) return _isSameNumber(a: a, b: b);
  if (a is bool && b is bool) return a == b;
  if (!_isJson(a) || !_isJson(b)) return null;
  return _isSame(a: a, b: b);
}

/// Whether [value] is made of JSON values only, all the way down.
bool _isJson(Object? value) {
  if (value == null || value is String || value is bool) return true;
  if (value is num) return value.isFinite;
  if (value is List<Object?>) return value.every(_isJson);
  if (value is Map<Object?, Object?>) {
    return value.entries.every((entry) => entry.key is String && _isJson(entry.value));
  }
  return false;
}

/// Whether [a] and [b], both JSON, give the same JSON text.
bool _isSame({required Object? a, required Object? b}) {
  if (a is num) return b is num && (a is int) == (b is int) && _isSameNumber(a: a, b: b);
  if (a is List<Object?>) {
    if (b is! List<Object?> || a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (!_isSame(a: a[index], b: b[index])) return false;
    }
    return true;
  }
  if (a is Map<Object?, Object?>) {
    if (b is! Map<Object?, Object?> || a.length != b.length) return false;
    final others = b.entries.iterator;
    for (final entry in a.entries) {
      others.moveNext();
      final other = others.current;
      if (entry.key != other.key || !_isSame(a: entry.value, b: other.value)) return false;
    }
    return true;
  }
  return a == b;
}

/// Whether [a] and [b] are equal, a `-0.0` apart from `0.0`, which `==`
/// takes for the same number.
///
/// ```dart
/// isSameValue(1, 1); // true
/// isSameValue(-0.0, 0.0); // false
/// ```
@internal
bool isSameValue({required Object? a, required Object? b}) {
  if (a is num && b is num) return _isSameNumber(a: a, b: b);
  return identical(a, b) || a == b;
}

/// Whether [a] and [b] are the same number, the sign of a zero included.
bool _isSameNumber({required num a, required num b}) => a == b && (a != 0 || a.isNegative == b.isNegative);
