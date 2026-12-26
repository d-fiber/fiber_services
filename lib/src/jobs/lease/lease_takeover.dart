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

import 'package:fiber_services/src/jobs/lease/lease_owner.dart';
import 'package:meta/meta.dart';

/// Whether an engine may take over a job another engine left running.
///
/// A job stays `running` with the lease of its engine while its attempt
/// runs. When that engine is gone, its attempt is over, and another engine
/// takes the job over and counts the attempt as interrupted. When the
/// engine still lives, as a wake run in the background while the app
/// opens, the job is left to it.
@internal
final class LeaseTakeover {
  /// The engine that asks.
  final LeaseOwner me;

  /// Whether the platform runs one process per app, as Android and iOS do,
  /// so that an owner of another process is dead.
  final bool isOneProcessPerApp;

  /// Whether an engine of this process, named by its part of the owner,
  /// still runs.
  final bool Function(String engine) isEngineAlive;

  /// The rule of [me], on a platform with one process per app when
  /// [isOneProcessPerApp], asking [isEngineAlive] for the engines of its
  /// own process.
  const LeaseTakeover({required this.me, required this.isOneProcessPerApp, required this.isEngineAlive});

  /// Whether [me] may take over a job leased to [owner] until [until],
  /// at [now].
  ///
  /// A job without an owner was left by a version without leases, or by
  /// an engine that never wrote one: it is taken. An owner of this process
  /// is taken once its engine is gone, whatever the time. An owner of
  /// another process is taken at once where an app has one process, and
  /// once its lease ran out elsewhere, such as two windows of a desktop
  /// app.
  bool isTakeable({required String? owner, required DateTime? until, required DateTime now}) {
    final holder = LeaseOwner.parse(owner);
    if (holder == null) return true;
    if (holder == me) return false;
    if (holder.process == me.process) return !isEngineAlive(holder.engine);
    if (isOneProcessPerApp) return true;
    return until == null || until.isBefore(now);
  }
}
