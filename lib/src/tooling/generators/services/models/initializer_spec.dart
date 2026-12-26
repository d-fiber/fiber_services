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

/// One `@Initialize` function of `lib/init.dart`, as the first pass of the
/// builder read it and the second pass calls it at the start of
/// `Services._create()`.
final class InitializerSpec {
  /// The name of the function.
  final String name;

  /// The library that declares [name], `lib/init.dart` of the package.
  final String libraryUri;

  /// Whether it returns a `Future<void>`, which the generated code awaits.
  final bool isAsync;

  /// A function [name] of [libraryUri], awaited when [isAsync] is `true`.
  const InitializerSpec({required this.name, required this.libraryUri, required this.isAsync});

  /// A function saved by [toJson].
  factory InitializerSpec.fromJson(Map<String, Object?> json) => InitializerSpec(
    name: json['name'] as String? ?? '',
    libraryUri: json['libraryUri'] as String? ?? '',
    isAsync: json['isAsync'] as bool? ?? false,
  );

  /// This function, saved between the two passes of the builder.
  Map<String, Object?> toJson() => {'name': name, 'libraryUri': libraryUri, 'isAsync': isAsync};
}
