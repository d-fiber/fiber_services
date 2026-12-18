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

import 'package:fiber_services/fiber_services.dart';

/// What the `@Initialize` functions and the service of the initialize
/// scenarios did, in order, and how the next scenario wants them to behave.
// The functions and the service of a scenario write to the same journal, so
// its members are static.
// ignore: avoid_classes_with_only_static_members
abstract final class InitializeJournal {
  /// What ran, in order: each function by its name, `created:ready` and
  /// `init:ready` for the service.
  static final List<String> events = [];

  /// Whether the last function throws a [StateError].
  static bool isLastFailing = false;

  /// The launch count the async function read back after it stored it.
  static int? launchCount;

  /// The encrypted token the async function read back after it stored it.
  static String? token;

  /// Forgets what the last scenario did.
  static void reset() {
    events.clear();
    isLastFailing = false;
    launchCount = null;
    token = null;
  }
}

/// The only service of the initialize scenarios, which records when it is
/// created and started.
final class ReadyService extends ServiceImpl {
  /// Records that it was created.
  ReadyService() {
    InitializeJournal.events.add('created:ready');
  }

  @override
  Future<void> init() async => InitializeJournal.events.add('init:ready');
}
