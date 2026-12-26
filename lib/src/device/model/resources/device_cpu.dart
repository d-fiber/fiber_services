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
import 'package:fiber_services/src/device/model/resources/cpu_architecture.dart';
import 'package:flutter/foundation.dart';

/// The processor of a desktop, to size a pool of workers or back off while
/// the computer is busy.
@immutable
final class DeviceCpu with Parity {
  /// The number of logical cores: how many tasks can run at once.
  final int cores;

  /// The name of the processor (`Apple M2 Pro`, `Intel(R) Core(TM)
  /// i7-12700H`), `null` when unknown.
  final String? model;

  /// The architecture of the processor itself, not of the app.
  final CpuArchitecture architecture;

  /// How busy all the cores are together, from 0 to 1, rounded to 0.01.
  ///
  /// Measured over at least one second, so a first read has none yet and
  /// gives `null`; updated every 5 seconds while followed.
  final double? load;

  /// A processor of [cores] cores.
  const DeviceCpu({required this.cores, required this.model, required this.architecture, this.load});

  @override
  void props(ParityProps props) => props
    ..value(name: 'cores', value: cores)
    ..value(name: 'model', value: model)
    ..value(name: 'architecture', value: architecture)
    ..value(name: 'load', value: load);

  @override
  String toString() =>
      'DeviceCpu($model, $cores cores, ${architecture.name}, '
      'load: $load)';
}
