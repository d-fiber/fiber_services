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

import 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:meta/meta.dart';

/// Whether the app runs on the web, where `0` and `0.0` are one number.
const bool _isWeb = identical(0, 0.0);

/// Replaces whether the app runs on the web for [webSafeInt], so that a
/// test run on the VM checks the web; `null` to follow the platform.
@visibleForTesting
@internal
bool? debugIntsAreWeb;

/// [value], set on the preference of [key], once checked that the browser
/// keeps it exactly.
///
/// On the web every number is a `double`, so an `int` beyond 2^53 - 1
/// would be rounded when it is kept. On a phone or a desktop every `int`
/// passes.
///
/// Throws a [PreferenceIntPrecisionError] on the web when [value] is
/// beyond what a browser keeps exactly.
@internal
int webSafeInt({
  required PreferenceKey key,
  required int value,
  required bool isEncrypted,
}) {
  if (!(debugIntsAreWeb ?? _isWeb) ||
      (value >= PreferenceIntPrecisionError.minSafe &&
          value <= PreferenceIntPrecisionError.maxSafe)) {
    return value;
  }
  throw PreferenceIntPrecisionError(
    key: key,
    value: value,
    isEncrypted: isEncrypted,
  );
}
