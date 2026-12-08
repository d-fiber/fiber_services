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

import 'dart:isolate';
import 'dart:ui';

import 'package:fiber_services/src/core/jobs/options/job_workers.dart';
import 'package:fiber_services/src/core/jobs/registry/job_registry.dart';
import 'package:meta/meta.dart';

/// What a worker isolate gets when it is spawned.
@internal
final class WorkerStart {
  /// The kinds of jobs, the same constant as on the main isolate.
  final JobRegistry registry;

  /// What the worker runs before its first task, `null` for nothing.
  final JobWorkerSetup? setup;

  /// The token of the root isolate, `null` outside a Flutter app.
  final RootIsolateToken? token;

  /// Where the worker sends its messages.
  final SendPort replies;

  /// A worker that builds its tasks with [registry], runs [setup] first,
  /// reaches the plugins with [token], and answers on [replies].
  const WorkerStart({
    required this.registry,
    required this.setup,
    required this.token,
    required this.replies,
  });
}
