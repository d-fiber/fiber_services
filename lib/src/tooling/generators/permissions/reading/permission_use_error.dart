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

/// A use of `permissions` the build cannot read, which stops it: the build
/// must know every permission and option to write the native files.
final class PermissionUseError implements Exception {
  /// The file, from the package folder.
  final String file;

  /// `permissions` kept or passed as a value.
  static const String keptMessage =
      '`permissions` must be read as `permissions.<permission>`, so that the build knows which permission the app '
      'uses.';

  /// An option of `request` that is not a constant.
  static const String optionMessage =
      'The options of `request` must be constants. Write two calls, one per case, inside an `if`.';

  /// A `request` with options on a part that is not `permissions.<x>`.
  static const String partMessage = 'Call `request` with options on `permissions.<permission>` itself.';

  /// The line, from 1.
  final int line;

  /// What is wrong and what to write instead.
  final String message;

  /// The error at [line] of [file].
  const PermissionUseError({required this.file, required this.line, required this.message});

  @override
  String toString() => '$file:$line: $message';
}
