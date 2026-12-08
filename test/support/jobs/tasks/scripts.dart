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

/// What a scripted task does when it runs, given its context.
typedef Script = Future<JobOutcome> Function(JobContext context);

/// The scripts of the scripted tasks of a test, by label, and what ran.
///
/// A task is const data, so a test cannot give it a callback: it gives
/// the task a label, and the script of that label here.
// The scripts are shared by the tasks, which are const, so they are static.
// ignore: avoid_classes_with_only_static_members
abstract final class Scripts {
  static final Map<String, Script> _scripts = {};

  /// The labels of the attempts that started, in order.
  static final List<String> started = [];

  /// The contexts of the attempts that started, in order.
  static final List<JobContext> contexts = [];

  /// The typed tasks that ran, in order.
  static final List<JobTask> received = [];

  /// Runs [script] for each attempt of the tasks labelled [label].
  static void on({required String label, required Script script}) =>
      _scripts[label] = script;

  /// Runs the script of [label], `JobOutcome.done()` without one.
  static Future<JobOutcome> run({
    required String label,
    required JobContext context,
  }) {
    started.add(label);
    contexts.add(context);
    final script = _scripts[label];
    return script == null
        ? Future<JobOutcome>.value(const JobOutcome.done())
        : script(context);
  }

  /// Forgets every script and every run.
  static void reset() {
    _scripts.clear();
    started.clear();
    contexts.clear();
    received.clear();
  }
}
