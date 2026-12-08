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

/// How far the network of the device reaches, from no network at all to
/// the internet answering.
///
/// Use it to tell the user why a request cannot work, instead of a bare
/// "offline": behind a Wi-Fi login page the fix is to log in, on a degraded
/// network it is to wait or retry.
///
/// ```dart
/// final message = switch (network.reachability) {
///   NetworkReachability.offline => 'No network',
///   NetworkReachability.waiting => 'Connecting…',
///   NetworkReachability.captive => 'Log in to the Wi-Fi to continue',
///   NetworkReachability.degraded => 'The connection is unstable',
///   NetworkReachability.online => null,
/// };
/// ```
///
/// The model is optimistic: a network that is up counts as online until a
/// check or the requests of the app prove otherwise, so the app never
/// starts offline by mistake.
enum NetworkReachability {
  /// No network: no link, or no route to the internet.
  offline,

  /// A network just came up and the system has not confirmed it yet. Short
  /// lived; Android reports it while it validates a new network.
  waiting,

  /// A login page (hotel, airport, train Wi-Fi) stands between the device
  /// and the internet.
  captive,

  /// The network is up, but the internet does not answer well: the check
  /// of the system failed, or several requests of the app timed out in a
  /// row (see `NetworkPart.report`).
  degraded,

  /// The internet answers.
  online;

  /// Whether a request has a chance to go through: [online] or [degraded].
  bool get isUsable => this == online || this == degraded;
}
