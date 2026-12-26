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

import 'package:fiber_services/src/tooling/generators/jobs/models/param_codec.dart';

/// One parameter of the constructor of a task, and the field it sets.
final class ParamSpec {
  /// The name of the parameter and of its field.
  final String name;

  /// Whether the parameter is named.
  final bool isNamed;

  /// Whether the field can be null.
  final bool isNullable;

  /// How the field is kept.
  final ParamCodec codec;

  /// The default value of the parameter, as its constructor writes it,
  /// `null` without one: a job saved before the parameter was added takes
  /// it.
  final String? defaultValue;

  /// The parameter [name], named when [isNamed], whose field is kept
  /// through [codec], nullable when [isNullable], taking [defaultValue]
  /// when a saved job lacks it.
  const ParamSpec({
    required this.name,
    required this.isNamed,
    required this.isNullable,
    required this.codec,
    this.defaultValue,
  });

  /// The code of the JSON value of the field of `task`.
  String get encoded {
    final value = codec.encode('value');
    if (!isNullable || value == 'value') return codec.encode('task.$name');
    return 'switch (task.$name) { null => null, final value => '
        '$value }';
  }

  /// The code of the argument read from `params`, with its name when the
  /// parameter is named: its default value when the saved job lacks it,
  /// and `null` for a nullable one. A field the task no longer has is
  /// never read.
  String get decoded {
    final read = isNullable
        ? "switch (params['$name']) { null => null, final Object value => "
              "${codec.decode('value')} }"
        : codec.decode("params['$name']");
    final value = defaultValue == null ? read : "(params.has('$name') ? $read : $defaultValue)";
    return isNamed ? '$name: $value' : value;
  }
}
