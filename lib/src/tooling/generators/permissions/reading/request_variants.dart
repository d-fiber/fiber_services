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

/// The variants of a `request` of one kind of permission, read by the
/// build from the options of the call: what the native setup of the app
/// must declare.
///
/// ```dart
/// RequestVariants.forKind('location').fromOptions({'use': 'always'}); // ['precise', 'always']
/// ```
sealed class RequestVariants {
  const RequestVariants();

  /// The variants of the permission [kind], such as `location`; a kind
  /// without options has none.
  factory RequestVariants.forKind(String kind) => switch (kind) {
    'location' => const LocationVariants(),
    'calendar' => const CalendarVariants(),
    'bluetooth' => const BluetoothVariants(),
    _ => const NoVariants(),
  };

  /// The variants of `request()` without options, for a part passed along,
  /// such as to `Permissions.request`.
  List<String> get defaults;

  /// The variants of a `request` given [options], the constant of each
  /// named argument by its name.
  List<String> fromOptions(Map<String, String?> options);
}

/// The location: precise or approximate, and always or while in use.
final class LocationVariants extends RequestVariants {
  /// The variants of the location.
  const LocationVariants();

  @override
  List<String> get defaults => const ['precise'];

  @override
  List<String> fromOptions(Map<String, String?> options) => [
    switch (options['precision']) {
      'approximate' => 'approximate',
      _ => 'precise',
    },
    if (options['use'] == 'always') 'always',
  ];
}

/// The calendar: full access or write only.
final class CalendarVariants extends RequestVariants {
  /// The variants of the calendar.
  const CalendarVariants();

  @override
  List<String> get defaults => const ['full'];

  @override
  List<String> fromOptions(Map<String, String?> options) => [
    if (options['access'] == 'writeOnly') 'writeOnly' else 'full',
  ];
}

/// Bluetooth: the uses asked for, scanning and connecting by default.
final class BluetoothVariants extends RequestVariants {
  /// The variants of Bluetooth.
  const BluetoothVariants();

  @override
  List<String> get defaults => const ['scan', 'connect'];

  @override
  List<String> fromOptions(Map<String, String?> options) => switch (options['uses']) {
    final String uses => uses.split(','),
    _ => defaults,
  };
}

/// A kind of permission whose `request` takes no option.
final class NoVariants extends RequestVariants {
  /// The variants of a kind without options.
  const NoVariants();

  @override
  List<String> get defaults => const <String>[];

  @override
  List<String> fromOptions(Map<String, String?> options) => const <String>[];
}
