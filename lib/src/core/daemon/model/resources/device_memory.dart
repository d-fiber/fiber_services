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
import 'package:fiber_services/src/core/daemon/model/resources/memory_pressure.dart';
import 'package:flutter/foundation.dart';

/// The memory of the device, on phones and desktops, to size a cache.
///
/// [availableBytes] is rounded down to [granularity], so small moves of
/// memory are not changes.
@immutable
final class DeviceMemory with Parity {
  /// The step [availableBytes] is rounded to: 100 MiB.
  static const int granularity = 100 * 1024 * 1024;

  /// The physical memory of the device, in bytes.
  final int totalBytes;

  /// The memory the app can still use before the system steps in, in
  /// bytes, rounded down to [granularity].
  ///
  /// Use it to size a cache: keep what you hold in memory well below it.
  /// On iOS it is what is left to the app before the system stops it; on
  /// Android, what is left before the system runs low and starts stopping
  /// apps; on a desktop, the memory the system can still give. Updated
  /// every 30 seconds while followed and the app is in the foreground, and
  /// at each warning of the system. `null` where the system does not
  /// measure it, such as the iOS simulator.
  ///
  /// ```dart
  /// final available = Daemon.instance.memory.value?.availableBytes;
  /// final cacheBytes = available == null ? 64 << 20 : available ~/ 8;
  /// ```
  final int? availableBytes;

  /// The last warning of the system about its memory, `null` where it
  /// sends none or before the first one.
  final MemoryPressure? pressure;

  /// A device with [totalBytes] of memory, [availableBytes] of it free.
  const DeviceMemory({
    required this.totalBytes,
    this.availableBytes,
    this.pressure,
  });

  /// A device with [totalBytes], [availableBytes] rounded down to
  /// [granularity] and kept between zero and the total, `null` when the
  /// platform does not report it.
  factory DeviceMemory.rounded({
    required int totalBytes,
    required int? availableBytes,
    MemoryPressure? pressure,
  }) {
    final total = totalBytes < 0 ? 0 : totalBytes;
    final available = availableBytes?.clamp(0, total);
    return DeviceMemory(
      totalBytes: total,
      availableBytes: available == null
          ? null
          : available - available % granularity,
      pressure: pressure,
    );
  }

  @override
  void props(ParityProps props) => props
    ..value('totalBytes', totalBytes)
    ..value('availableBytes', availableBytes)
    ..value('pressure', pressure);
}
