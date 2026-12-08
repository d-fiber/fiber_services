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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';

import 'fake_device_source.dart';

/// The failure a [ScenarioDeviceSource] throws when told to fail.
final class SourceFailure implements Exception {
  /// A failure of the source.
  const SourceFailure();

  @override
  String toString() => 'SourceFailure';
}

/// A device source whose failures, delays and answers the test drives.
final class ScenarioDeviceSource implements DeviceSource {
  /// Every set of topics asked to [listen], in order.
  final List<Set<DaemonTopic>> listened = [];

  /// Every set of topics asked to [read], in order.
  final List<Set<DaemonTopic>> reads = [];

  /// What a read answers, before the restriction to the topics asked.
  DeviceState? device = fakeDevice(50);

  /// How many of the next calls to [listen] throw a [SourceFailure].
  int listenFailures = 0;

  /// How many of the next calls to [read] throw a [SourceFailure].
  int readFailures = 0;

  /// While set, every read waits for it to complete.
  Completer<void>? readGate;
  ValueChanged<DeviceState>? _onChange;

  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    reads.add(topics);
    await readGate?.future;
    if (readFailures > 0) {
      readFailures--;
      throw const SourceFailure();
    }
    return device?.restrictedTo(topics);
  }

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    listened.add(topics);
    if (listenFailures > 0) {
      listenFailures--;
      throw const SourceFailure();
    }
    _onChange = onChange;
  }

  /// Sends [state] as the native code does after a change.
  void emit(DeviceState state) => _onChange?.call(state);
}
