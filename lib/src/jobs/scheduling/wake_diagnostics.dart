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

import 'dart:convert';

import 'package:fiber_blackbox/fiber_blackbox.dart';
import 'package:fiber_chrono/fiber_chrono.dart';
import 'package:fiber_log/fiber_log.dart';
import 'package:meta/meta.dart';

/// What the app asked of its logs, its timings and its crashes, for a wake
/// that runs without the app to keep them the same way.
@internal
@immutable
final class WakeDiagnostics {
  /// The options of the logs.
  final LogOptions log;

  /// The options of the timings.
  final ChronoOptions chrono;

  /// The options of the crashes.
  final BlackboxOptions blackbox;

  /// The diagnostics of a wake, each with the options of the app.
  const WakeDiagnostics({
    this.log = const LogOptions(),
    this.chrono = const ChronoOptions(),
    this.blackbox = const BlackboxOptions(),
  });

  /// The diagnostics [message] describes, the defaults for what it lacks.
  factory WakeDiagnostics.fromMessage(String? message) {
    final json = message == null ? null : jsonDecode(message);
    if (json is! Map<String, Object?>) return const WakeDiagnostics();
    final log = json['log'];
    final chrono = json['chrono'];
    final blackbox = json['blackbox'];
    return WakeDiagnostics(
      log: log is Map<String, Object?>
          ? LogOptions(
              keepFor: _duration(milliseconds: log['keepFor'], fallback: LogOptions.defaultKeepFor),
            )
          : const LogOptions(),
      chrono: chrono is Map<String, Object?>
          ? ChronoOptions(
              isEnabled: chrono['isEnabled'] != false,
              keepFor: _duration(milliseconds: chrono['keepFor'], fallback: ChronoOptions.maxKeepFor),
              maxCalls: _int(value: chrono['maxCalls'], fallback: const ChronoOptions().maxCalls),
              slowSync: _duration(milliseconds: chrono['slowSync'], fallback: const ChronoOptions().slowSync),
              slowAsync: _duration(milliseconds: chrono['slowAsync'], fallback: const ChronoOptions().slowAsync),
            )
          : const ChronoOptions(),
      blackbox: blackbox is Map<String, Object?>
          ? BlackboxOptions(
              isEnabled: blackbox['isEnabled'] != false,
              keepFor: _duration(milliseconds: blackbox['keepFor'], fallback: BlackboxOptions.maxKeepFor),
              maxCrashes: _int(value: blackbox['maxCrashes'], fallback: const BlackboxOptions().maxCrashes),
              maxPerMinute: _int(value: blackbox['maxPerMinute'], fallback: const BlackboxOptions().maxPerMinute),
            )
          : const BlackboxOptions(),
    );
  }

  /// These diagnostics as the message the system side keeps for the wakes.
  String toMessage() => jsonEncode({
    'log': {'keepFor': log.keepFor.inMilliseconds},
    'chrono': {
      'isEnabled': chrono.isEnabled,
      'keepFor': chrono.keepFor.inMilliseconds,
      'maxCalls': chrono.maxCalls,
      'slowSync': chrono.slowSync.inMilliseconds,
      'slowAsync': chrono.slowAsync.inMilliseconds,
    },
    'blackbox': {
      'isEnabled': blackbox.isEnabled,
      'keepFor': blackbox.keepFor.inMilliseconds,
      'maxCrashes': blackbox.maxCrashes,
      'maxPerMinute': blackbox.maxPerMinute,
    },
  });

  static Duration _duration({required Object? milliseconds, required Duration fallback}) =>
      milliseconds is int ? Duration(milliseconds: milliseconds) : fallback;

  static int _int({required Object? value, required int fallback}) => value is int ? value : fallback;

  @override
  bool operator ==(Object other) =>
      other is WakeDiagnostics &&
      other.log.keepFor == log.keepFor &&
      other.chrono == chrono &&
      other.blackbox == blackbox;

  @override
  int get hashCode => Object.hash(log.keepFor, chrono, blackbox);
}
