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

import 'package:fiber_parity/parity.dart';
import 'package:flutter/foundation.dart';

/// The storage where the app keeps its files, to clear a cache or warn
/// before a large download.
///
/// Updated every minute while followed. [freeBytes] is rounded down to
/// [granularity], so writing a small file does not count as a change.
///
/// ```dart
/// final storage = await Daemon.instance.storage.read();
/// if (storage != null && storage.isLow) {
///   clearImageCache();
/// }
/// ```
@immutable
final class DeviceStorage with Parity {
  /// The step [freeBytes] is rounded to: 100 MiB.
  static const int granularity = 100 * 1024 * 1024;

  /// Below this free space, the storage is low: 1 GiB.
  static const int lowFreeBytes = 1024 * 1024 * 1024;

  /// The size of the volume, in bytes. On the web, the quota of the site.
  final int totalBytes;

  /// The space the app can still use, in bytes, rounded down to
  /// [granularity].
  final int freeBytes;

  /// A volume of [totalBytes] with [freeBytes] left.
  const DeviceStorage({required this.totalBytes, required this.freeBytes});

  /// A volume of [totalBytes] with [freeBytes] left, rounded down to
  /// [granularity] so that small writes are not changes. Negative values
  /// count as zero, and the free space never exceeds the total.
  factory DeviceStorage.rounded({
    required int totalBytes,
    required int freeBytes,
  }) {
    final total = totalBytes < 0 ? 0 : totalBytes;
    final free = freeBytes.clamp(0, total);
    return DeviceStorage(
      totalBytes: total,
      freeBytes: free - free % granularity,
    );
  }

  /// The part of the volume in use, from 0 to 1.
  double get usedFraction =>
      totalBytes <= 0 ? 0 : 1 - freeBytes.clamp(0, totalBytes) / totalBytes;

  /// Whether less than [lowFreeBytes] is left: time to clear a cache or to
  /// warn before a large download.
  bool get isLow => freeBytes < lowFreeBytes;

  @override
  void props(ParityProps props) => props
    ..value('totalBytes', totalBytes)
    ..value('freeBytes', freeBytes);
}
