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

/// The device and its operating system, on phones and desktops.
///
/// The web reports [DeviceHardware.unknown], since a page can only guess
/// them.
@immutable
final class DeviceHardware with Parity {
  /// A device the platform could not describe.
  static const DeviceHardware unknown = DeviceHardware(manufacturer: null, model: null, osName: '', osVersion: '');

  /// The maker (`Samsung`, `Apple`, `Dell Inc.`), `null` when unknown.
  final String? manufacturer;

  /// The model id (`SM-S928B`, `iPhone15,2`, `MacBookPro18,3`, `XPS 15
  /// 9520`), `null` when unknown.
  final String? model;

  /// The operating system (`Android`, `iOS`, `iPadOS`, `macOS`, `Windows`,
  /// the distribution on Linux), empty when unknown.
  final String osName;

  /// The version of the operating system (`14`, `17.5`, `10.0.22631`,
  /// `24.04`), empty when unknown.
  final String osVersion;

  /// Whether the phone can give haptic feedback. `null` on a desktop and
  /// the web.
  final bool? isHapticsSupported;

  /// A device of [model], running [osName] [osVersion].
  const DeviceHardware({
    required this.manufacturer,
    required this.model,
    required this.osName,
    required this.osVersion,
    this.isHapticsSupported,
  });

  @override
  void props(ParityProps props) => props
    ..value(name: 'manufacturer', value: manufacturer)
    ..value(name: 'model', value: model)
    ..value(name: 'osName', value: osName)
    ..value(name: 'osVersion', value: osVersion)
    ..value(name: 'isHapticsSupported', value: isHapticsSupported);
}
