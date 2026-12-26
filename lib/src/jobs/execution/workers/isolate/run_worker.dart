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

import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:fiber_services/src/jobs/definition/registry/job_index.dart';
import 'package:fiber_services/src/jobs/execution/attempt/error_description.dart';
import 'package:fiber_services/src/jobs/execution/workers/isolate/worker_attempt.dart';
import 'package:fiber_services/src/jobs/execution/workers/messages/from_worker.dart';
import 'package:fiber_services/src/jobs/execution/workers/messages/to_worker.dart';
import 'package:fiber_services/src/jobs/execution/workers/messages/worker_start.dart';
import 'package:flutter/services.dart';
import 'package:meta/meta.dart';

/// The body of a worker isolate: it makes the plugins usable, runs the
/// setup of the app, then runs each task it is sent, one at a time.
///
/// An error its tasks do not catch, or a setup that throws, stops the
/// worker, and the attempt counts as crashed: the worker sends the type,
/// the message and the stack of the error before it stops.
@internal
Future<void> runWorker(WorkerStart start) async =>
    runZonedGuarded(() => unawaited(_serve(start: start, zone: Zone.current)), (error, stackTrace) {
      start.replies.send(
        WorkerCrashed(type: '${error.runtimeType}', message: describeError(error), stackTrace: '$stackTrace'),
      );
      Isolate.exit();
    });

Future<void> _serve({required WorkerStart start, required Zone zone}) async {
  if (start.token case final token?) {
    BackgroundIsolateBinaryMessenger.ensureInitialized(token);
    DartPluginRegistrant.ensureInitialized();
  }
  await start.setup?.call();
  final index = JobIndex(start.registry);
  WorkerAttempt? current;
  final orders = RawReceivePort();
  void onOrder(Object? message) {
    if (message is! ToWorker) return;
    switch (message) {
      case final WorkerOrder order:
        final attempt = WorkerAttempt(order: order, index: index, replies: start.replies);
        current = attempt;
        zone.run(() => unawaited(attempt.run()));
      case WorkerCancel(:final run) when current?.order.run == run:
        current?.cancel();
      case WorkerCancel():
        break;
    }
  }

  orders.handler = onOrder;
  start.replies.send(WorkerReady(orders.sendPort));
}
