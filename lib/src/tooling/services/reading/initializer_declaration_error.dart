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

import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

/// An `@Initialize` that the generated code cannot call as written, which
/// stops the build with a message that says what to change, pointing at
/// the declaration.
sealed class InitializerDeclarationError extends InvalidGenerationSourceError {
  /// The error of [element] that stops the build with [message].
  InitializerDeclarationError({required String message, required Element element}) : super(message, element: element);
}

/// The annotation is outside of `lib/init.dart`, or on something else than
/// a top-level function.
final class MisplacedInitializerError extends InitializerDeclarationError {
  /// The error of [element], annotated in the file [path], while the
  /// functions to call are read from [initFile].
  MisplacedInitializerError({required Element element, required String path, required String initFile})
    : super(
        message:
            '@Initialize goes on a top-level function of $initFile, the only '
            'file the generated code calls them from: move ${element.displayName} '
            'of $path there.',
        element: element,
      );
}

/// The function cannot be called by the generated code as written.
final class InvalidInitializerSignatureError extends InitializerDeclarationError {
  /// The error of the function [element], for [reason], the end of the
  /// sentence `setUpZones ...`.
  InvalidInitializerSignatureError({required TopLevelFunctionElement element, required String reason})
    : super(
        message:
            '@Initialize goes on a public function without parameter that returns '
            'void or Future<void>: ${element.displayName} $reason.',
        element: element,
      );
}
