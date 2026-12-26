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

/// One use of `permissions.<kind>` in a services package, as the build
/// finds it and saves it in `.permission.json`.
final class PermissionUse {
  /// The kind, such as `camera`.
  final String kind;

  /// The class of the service that uses it, such as `ScanServiceImpl`.
  final String owner;

  /// The file, from the package folder.
  final String file;

  /// The line of the use, from 1.
  final int line;

  /// What the use needs beyond reading: `precise`, `approximate`,
  /// `always`, `full`, `writeOnly`, `scan`, `connect`, `advertise`; empty
  /// for a read.
  final List<String> variants;

  /// The use of [kind] by [owner] at [line] of [file], needing [variants].
  const PermissionUse({
    required this.kind,
    required this.owner,
    required this.file,
    required this.line,
    this.variants = const <String>[],
  });

  /// The use saved as [json].
  factory PermissionUse.fromJson(Map<String, Object?> json) => PermissionUse(
    kind: json['kind']! as String,
    owner: json['service']! as String,
    file: json['file']! as String,
    line: json['line']! as int,
    variants: [...(json['variants']! as List<Object?>).whereType<String>()],
  );

  /// The use as JSON, as `lib/gen/permissions.json` lists it.
  Map<String, Object?> toJson() => {'service': owner, 'file': file, 'line': line, 'variants': variants, 'kind': kind};
}
