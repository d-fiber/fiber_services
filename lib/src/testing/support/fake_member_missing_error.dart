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

/// A member of a generated fake was used, but the test did not give it to
/// the fake's constructor.
///
/// The generated `FakeCounterService` of a `CounterService` takes each
/// member of the contract by name, and only the members the test reads:
///
/// ```dart
/// final counter = FakeCounterService(count: Observable(value: 3));
/// await counter.increment(); // throws: increment was not given
/// ```
final class FakeMemberMissingError extends Error {
  /// The generated fake, such as `FakeCounterService`.
  final String fake;

  /// The member of the contract that was used, such as `increment`.
  final String member;

  /// The error of [member], used on [fake] without being given.
  FakeMemberMissingError({required this.fake, required this.member});

  @override
  String toString() =>
      'FakeMemberMissingError: $fake.$member was used, but the test did not give it: '
      'write $fake($member: ...) with what the test expects.';
}
