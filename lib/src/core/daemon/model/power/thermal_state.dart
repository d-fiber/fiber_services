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

/// How hot the device is, as the system rates it.
///
/// When the device is hot, the system slows the processor down, so the app
/// should do less: pause background work, skip heavy animations.
///
/// ```dart
/// Daemon.instance.thermal.stream.listen((state) {
///   if (state.isHot) {
///     pauseBackgroundWork();
///   }
/// });
/// ```
enum ThermalState {
  /// The platform does not tell: a desktop, the web, or Android before 10,
  /// or nobody follows it.
  unknown,

  /// Normal temperature.
  nominal,

  /// Slightly warm: the system may start to slow down.
  fair,

  /// Hot: the system slows down, reduce the work now.
  serious,

  /// Very hot: the system is about to cut performance hard or shut down.
  critical;

  /// Whether the device is hot enough that the app should do less.
  bool get isHot => this == serious || this == critical;
}
