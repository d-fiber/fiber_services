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

/// A part of the device that can be followed on its own, given to
/// `Daemon.follow`.
///
/// ```dart
/// Daemon.instance.follow(
///   topics: {DaemonTopic.network, DaemonTopic.battery},
///   onChange: refresh,
/// );
/// ```
enum DaemonTopic {
  /// The network: kind, online, metered.
  network,

  /// The battery: level, charge state, power saving.
  battery,

  /// The desktop window: maximized, full screen, minimized.
  window,

  /// The storage: free and total space.
  storage,

  /// The thermal state.
  thermal,

  /// The sound of a phone: volume.
  audio,

  /// The memory: available and total bytes.
  memory,

  /// The data saver (Data Saver on Android, Low Data Mode on iOS).
  dataSaver,

  /// The time zone and the units of the system.
  region,

  /// Whether the screen can show HDR content.
  hdr,

  /// The keyboard, mouse and game controller connected to a phone.
  peripherals,

  /// The accessibility settings.
  accessibility,

  /// Notifications allowed and passcode of a phone.
  access,

  /// The processor of a desktop.
  cpu,

  /// The app and the hardware, which never change while the app runs.
  identity,
}
