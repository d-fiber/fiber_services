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

import 'package:fiber_services/src/tooling/shared/names/dart_names.dart';

/// How a parameter of a `@Track` is written into the fields of its event.
enum TrackValueKind {
  /// A number, a bool, or an extension type over one: written as it is.
  plain,

  /// An enum: written by its name.
  enumValue,

  /// A `@Json` model: each key of its `toJson`, prefixed with the name of
  /// the parameter.
  model,
}

/// A parameter of a `@Track`, as its `call` takes it and its event keeps
/// it.
final class TrackParameterSpec {
  /// The name of the parameter, such as `amountCents`.
  final String name;

  /// The type as the library writes it, such as `int` or `payments.PaymentMethod?`.
  final String type;

  /// How the value is written into the fields.
  final TrackValueKind kind;

  /// Whether the type is nullable.
  final bool isNullable;

  /// Whether the parameter is `required`.
  final bool isRequired;

  /// The code of its default value, `null` when it has none.
  final String? defaultCode;

  /// A parameter [name] of [type], written as [kind].
  const TrackParameterSpec({
    required this.name,
    required this.type,
    required this.kind,
    required this.isNullable,
    required this.isRequired,
    required this.defaultCode,
  });

  /// The key of its value in the fields, the name in snake_case:
  /// `amountCents` gives `amount_cents`.
  String get key => snakeCaseOf(name);

  /// The parameter as the signature of `call` declares it.
  String get declaration {
    final defaultValue = defaultCode;
    if (isRequired) return 'required $type $name';
    return defaultValue == null ? '$type $name' : '$type $name = $defaultValue';
  }
}

/// An event of an `@Analytics` group, a method annotated with `@Track`.
final class TrackSpec {
  /// The name of the method, such as `checkoutStarted`.
  final String method;

  /// The name the event is recorded with, such as
  /// `payment_checkout_started`.
  final String eventName;

  /// The parameters, in the order of the method.
  final List<TrackParameterSpec> parameters;

  /// The event [method] recorded as [eventName] with [parameters].
  const TrackSpec({required this.method, required this.eventName, required this.parameters});
}

/// An `@Analytics` group, read from its class.
final class AnalyticsGroupSpec {
  /// The name of the class, such as `PaymentAnalytics`.
  final String className;

  /// The tag, such as `payment`.
  final String tag;

  /// The getter of the group on `analytika`, such as `payment`.
  final String getter;

  /// The events, in the order of the class.
  final List<TrackSpec> tracks;

  /// The group [className] of [tag], reached by [getter].
  const AnalyticsGroupSpec({required this.className, required this.tag, required this.getter, required this.tracks});

  /// The start of the names of the classes of its events: the class without
  /// `Analytics`, such as `Payment`.
  String get prefix {
    final base = className.endsWith('Analytics') ? className.substring(0, className.length - 9) : className;
    return base.isEmpty ? className : base;
  }

  /// The class the getter of the group gives, such as
  /// `PaymentAnalyticsTracks`.
  String get tracksClass => '${className}Tracks';

  /// The class of the event [track], such as `PaymentSucceededTrack`.
  String trackClassOf(TrackSpec track) => '$prefix${pascalCase(track.method)}Track';

  /// The class of the values of [track], such as `PaymentSucceededSent`.
  String sentClassOf(TrackSpec track) => '$prefix${pascalCase(track.method)}Sent';

  /// Every class the part of the group declares.
  List<String> get classNames => [
    tracksClass,
    '${className}Extension',
    for (final track in tracks) ...[trackClassOf(track), sentClassOf(track)],
  ];
}
