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

import 'dart:typed_data';

import 'package:fiber_services/fiber_services.dart';

/// A job that keeps the processor busy: it hashes [megabytes] of data in
/// the background, so that the screen goes on scrolling while it computes.
@Job.background('hash')
final class HashJob extends JobTask {
  /// How much data it hashes, in megabytes.
  final int megabytes;
  static const int _fnvPrime = 0x01000193;
  static const int _fnvOffset = 0x811c9dc5;

  /// A job hashing [megabytes] of data.
  const HashJob(this.megabytes);

  @override
  Future<JobOutcome> run(JobContext context) async {
    final chunk = Uint8List(1 << 20);
    var hash = _fnvOffset;
    for (var done = 1; done <= megabytes; done++) {
      if (context.isCancelled) return const JobOutcome.retry();
      for (var index = 0; index < chunk.length; index++) {
        hash = ((hash ^ ((index + done) & 0xff)) * _fnvPrime) & 0xffffffff;
      }
      context.progress(done / megabytes);
    }
    return hash == 0
        ? const JobOutcome.fail('The data hashed to zero.')
        : const JobOutcome.done();
  }
}
