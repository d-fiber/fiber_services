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

/// The names the builder writes into the generated code: getters, fields
/// and classes, taken from the folders and the types of the services.
library;

/// The words of [text], split on `_`, `-` and the capitals of camelCase:
/// `shop_cart` and `shopCart` both give `[shop, cart]`.
List<String> wordsOf(String text) => text
    .replaceAllMapped(_camelBoundary, (match) => '${match[1]}_${match[2]}')
    .split(_separators)
    .where((word) => word.isNotEmpty)
    .map((word) => word.toLowerCase())
    .toList();

/// [text] as a lowerCamelCase name: `shop_cart` gives `shopCart`.
String camelCase(String text) {
  final words = wordsOf(text);
  if (words.isEmpty) return '';
  return words.first + words.skip(1).map(_capitalized).join();
}

/// [text] in snake_case: `shopCart`, `ShopCart` and `shop-cart` give
/// `shop_cart`.
String snakeCaseOf(String text) => wordsOf(text.replaceAll(RegExp('[^A-Za-z0-9]+'), '_')).join('_');

/// [text] as an UpperCamelCase name: `shop_cart` gives `ShopCart`.
String pascalCase(String text) => wordsOf(text).map(_capitalized).join();

/// Whether [name] can name a Dart member.
bool isIdentifier(String name) => _identifier.hasMatch(name) && !_reservedWords.contains(name);

/// A small letter or a digit followed by a capital, where camelCase starts
/// a new word.
final RegExp _camelBoundary = RegExp('([a-z0-9])([A-Z])');

/// The runs of `_` and `-` that separate the words of a snake or kebab
/// case name.
final RegExp _separators = RegExp('[_-]+');

/// A name Dart accepts for a member, reserved words aside.
final RegExp _identifier = RegExp(r'^[a-zA-Z_$][a-zA-Z0-9_$]*$');

/// [word] with its first letter in capital: `cart` gives `Cart`.
String _capitalized(String word) => word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);

/// The reserved words of Dart, which cannot name a member.
const Set<String> _reservedWords = {
  'assert',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'default',
  'do',
  'else',
  'enum',
  'extends',
  'false',
  'final',
  'finally',
  'for',
  'if',
  'in',
  'is',
  'new',
  'null',
  'rethrow',
  'return',
  'super',
  'switch',
  'this',
  'throw',
  'true',
  'try',
  'var',
  'void',
  'while',
  'with',
};
