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

import 'package:meta/meta.dart';

/// The engine that holds the lease of a running job: the process it runs
/// in, then the engine itself, written `<process>:<engine>` in the row.
@internal
@immutable
final class LeaseOwner {
  /// The process, the same for every engine of one launch.
  final String process;

  /// The engine, new at each start of a queue.
  final String engine;

  /// The engine [engine] of the process [process].
  const LeaseOwner({required this.process, required this.engine});

  /// The owner written as [value], `null` when it is not one.
  static LeaseOwner? parse(String? value) {
    if (value == null) return null;
    final separator = value.lastIndexOf(':');
    if (separator <= 0 || separator == value.length - 1) return null;
    return LeaseOwner(process: value.substring(0, separator), engine: value.substring(separator + 1));
  }

  /// How the owner is written in the row.
  String get value => '$process:$engine';

  @override
  bool operator ==(Object other) => other is LeaseOwner && other.process == process && other.engine == engine;

  @override
  int get hashCode => Object.hash(process, engine);

  @override
  String toString() => value;
}
