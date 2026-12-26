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

/// What the device must offer before a job starts, such as a network for
/// an upload.
///
/// A task declares what it needs:
///
/// ```dart
/// @override
/// List<JobRequirement> get requires => const [
///   JobRequirement.unmeteredNetwork,
///   JobRequirement.charging,
/// ];
/// ```
///
/// [network] works everywhere. [unmeteredNetwork], [charging],
/// [batteryNotLow] and [storageNotLow] work on phones and desktops, not on
/// the web, where `Jobs.enqueue` refuses them with a `JobsException` of
/// code `JobsErrorCode.unsupportedRequirement`.
///
/// A requirement is checked before each attempt starts. A job that runs
/// when its requirement goes away is not stopped: its task sees the error
/// of its request and answers `JobOutcome.retry()`.
enum JobRequirement {
  /// The internet answers, which is not the case behind a Wi-Fi login page.
  network,

  /// The internet answers on a network that is not billed by the amount
  /// used: no mobile network, no hotspot, no network marked as metered.
  unmeteredNetwork,

  /// The device runs on external power: charging, full, or a computer
  /// without a battery.
  charging,

  /// The battery is not low: above 20 percent (`DeviceBattery.lowLevel`)
  /// or plugged in, and the power saving mode is off, as the `daemon`
  /// reports it. Always met on a computer without a battery. Right for
  /// heavy work that can wait, such as a backup.
  batteryNotLow,

  /// The storage of the app has at least 1 GiB free
  /// (`DeviceStorage.lowFreeBytes`), as the `daemon` reports it, so that a
  /// task that writes files, such as a download, does not fill the device.
  storageNotLow;

  /// The bit of this requirement in a saved set of requirements. New
  /// requirements come last, so that the bits already saved keep their
  /// meaning.
  int get bit => 1 << index;
}
