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

/// The range a number preference keeps its values in, from [min] to [max],
/// each bound left out when `null`.
///
/// ```dart
/// const Bounds(min: 1, max: 9).clamp(42); // 9
/// const Bounds<int>(min: 1).clamp(-4); // 1
/// ```
@internal
final class Bounds<T extends num> {
  /// The smallest value of the range, `null` for no bound.
  final T? min;

  /// The largest value of the range, `null` for no bound.
  final T? max;

  /// The range from [min] to [max].
  const Bounds({this.min, this.max});

  /// Whether at least one bound is given.
  bool get isBounded => min != null || max != null;

  /// Whether some value fits: both bounds are numbers, and [min] is not
  /// greater than [max].
  bool get isValid {
    final min = this.min;
    final max = this.max;
    if ((min?.isNaN ?? false) || (max?.isNaN ?? false)) return false;
    return min == null || max == null || min <= max;
  }

  /// Whether [value] is between [min] and [max].
  bool contains(T value) {
    final min = this.min;
    final max = this.max;
    return (min == null || value >= min) && (max == null || value <= max);
  }

  /// [value], or the nearest bound when it is out of the range.
  T clamp(T value) {
    final min = this.min;
    final max = this.max;
    if (min != null && value < min) return min;
    if (max != null && value > max) return max;
    return value;
  }
}
