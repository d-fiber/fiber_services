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

import 'package:fiber_parity/fiber_parity.dart';
import 'package:flutter/foundation.dart';

/// The accessibility settings of the system, for a service or a ViewModel
/// that adapts to them outside the widget tree.
///
/// Every value on phones; on the web only [textScale], the others `null`.
/// Never on desktops.
@immutable
final class DeviceAccessibility with Parity {
  /// Whether a screen reader runs (TalkBack, VoiceOver, Switch Control):
  /// no carousel that moves on its own, announce the changes. `null` on
  /// the web.
  final bool? isScreenReaderOn;

  /// Whether the user asked for bold text (Android 12 and later, iOS).
  /// `null` on the web.
  final bool? isBoldText;

  /// Whether the user asked for more contrast (Android 14 and later, iOS).
  /// `null` on the web.
  final bool? isHighContrast;

  /// Whether the user asked for fewer animations (Remove animations on
  /// Android, Reduce Motion on iOS): no automatic motion, shorter
  /// transitions. `null` on the web.
  final bool? isReduceMotion;

  /// Whether the colors are inverted. `null` on the web.
  final bool? isInvertColors;

  /// The text size chosen by the user, 1 for the default, rounded to 0.05.
  final double textScale;

  /// The settings as the system reports them.
  const DeviceAccessibility({
    required this.isScreenReaderOn,
    required this.isBoldText,
    required this.isHighContrast,
    required this.isReduceMotion,
    required this.isInvertColors,
    required this.textScale,
  });

  /// Whether the text is enlarged enough (150 % and more) that a dense
  /// layout should become simpler.
  bool get isLargeText => textScale >= 1.5;

  @override
  void props(ParityProps props) => props
    ..value(name: 'isScreenReaderOn', value: isScreenReaderOn)
    ..value(name: 'isBoldText', value: isBoldText)
    ..value(name: 'isHighContrast', value: isHighContrast)
    ..value(name: 'isReduceMotion', value: isReduceMotion)
    ..value(name: 'isInvertColors', value: isInvertColors)
    ..value(name: 'textScale', value: textScale);

  @override
  String toString() =>
      'DeviceAccessibility(screenReader: $isScreenReaderOn, bold: '
      '$isBoldText, contrast: $isHighContrast, reduceMotion: '
      '$isReduceMotion, invert: $isInvertColors, textScale: $textScale)';
}
