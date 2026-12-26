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
import 'package:fiber_services/src/device/model/settings/measurement_system.dart';
import 'package:flutter/foundation.dart';

/// The time zone and the units of the system.
///
/// Use it to show dates in the user's time zone by name, or distances in
/// the units they expect. The language and the 24 hour format already come
/// with Flutter.
@immutable
final class DeviceRegion with Parity {
  /// The IANA id of the time zone (`Europe/Paris`, `America/New_York`),
  /// empty when unknown. Changes when the user travels or changes it.
  final String timeZoneId;

  /// The units of the region of the system, from its locale (see
  /// [MeasurementSystem.ofRegion]).
  final MeasurementSystem measurementSystem;

  /// The region in [timeZoneId], using [measurementSystem].
  const DeviceRegion({required this.timeZoneId, required this.measurementSystem});

  @override
  void props(ParityProps props) => props
    ..value(name: 'timeZoneId', value: timeZoneId)
    ..value(name: 'measurementSystem', value: measurementSystem);
}
