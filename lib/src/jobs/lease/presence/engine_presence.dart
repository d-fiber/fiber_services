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

import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:fiber_services/src/jobs/support/random_uuid.dart';
import 'package:meta/meta.dart';

/// The engines of the queue alive in this process, seen from every
/// isolate of it: the app and a wake run by the system share the process.
@internal
final class EnginePresence {
  static const String _prefix = 'fiber_services.jobs.engine.';
  final Map<String, RawReceivePort> _ports = {};

  /// The presence of the engines of this process.
  EnginePresence();

  /// The process, the same for every engine of this launch.
  String get process => '$pid';

  /// Whether the platform runs one process per app.
  bool get isOneProcessPerApp => Platform.isAndroid || Platform.isIOS;

  /// A new name for an engine.
  String newEngine() => randomUuid();

  /// Marks [engine] as alive until [leave].
  void enter(String engine) {
    final port = RawReceivePort();
    IsolateNameServer.removePortNameMapping('$_prefix$engine');
    IsolateNameServer.registerPortWithName(port.sendPort, '$_prefix$engine');
    _ports[engine] = port;
  }

  /// Marks [engine] as gone.
  void leave(String engine) {
    IsolateNameServer.removePortNameMapping('$_prefix$engine');
    _ports.remove(engine)?.close();
  }

  /// Whether [engine] of this process is alive.
  bool isAlive(String engine) => IsolateNameServer.lookupPortByName('$_prefix$engine') != null;
}
