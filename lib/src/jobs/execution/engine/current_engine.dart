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

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/jobs/execution/engine/job_engine.dart';
import 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
import 'package:meta/meta.dart';

/// The engine `Jobs.initialize()` started, read by the calls of `Jobs` and
/// by its reads.
@internal
// The app has one queue, so its engine is static.
// ignore: avoid_classes_with_only_static_members
abstract final class CurrentEngine {
  static JobEngine? _value;
  static final ObservableBoolean _isSet = ObservableBoolean();

  /// Whether an engine is started, now and as it changes, set with
  /// [value] so that it never tells otherwise: `Jobs.isInitialized`.
  static final Observable<bool> isSet = _isSet.observable();

  /// The engine started, `null` before `Jobs.initialize()` and after
  /// `Jobs.dispose()`.
  static JobEngine? get value => _value;

  static set value(JobEngine? engine) {
    _value = engine;
    _isSet.value = engine != null;
  }

  /// The engine started.
  ///
  /// Throws a `JobsException` of code `JobsErrorCode.notInitialized`
  /// without one.
  static JobEngine require() => _value ?? (throw const JobsException.notInitialized());
}
