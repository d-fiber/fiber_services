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

import 'dart:convert';
import 'dart:typed_data';

/// The saved parameters of a task, one value per field.
///
/// The code the build writes under `lib/gen/jobs/` writes and reads them,
/// so an app never builds one by hand.
extension type const JobParams(Map<String, Object?> json) implements Object {
  /// The value of the field [name], `null` when it is missing or null.
  Object? operator [](String name) => json[name];

  /// Whether the job was saved with the field [name]: a field added to its
  /// task after it was saved is missing, and takes its default value.
  bool has(String name) => json.containsKey(name);

  /// The value a field of type `Uint8List` is saved as: its [bytes] in
  /// base64.
  static String bytesToJson(Uint8List bytes) => base64Encode(bytes);

  /// The bytes of a field of type `Uint8List`, read back from the [json]
  /// that [bytesToJson] saved.
  static Uint8List bytesFromJson(Object? json) => base64Decode(json! as String);
}
