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
import 'package:fiber_services/src/tooling/generators/jobs/models/value_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a plain value is written in the JSON shape of its kind', () {
    // Arrange
    const dateTime = ValueCodec(kind: ValueKind.dateTime, ownPrefix: '');
    const bytes = ValueCodec(kind: ValueKind.bytes, ownPrefix: '');

    // Act
    final written = [dateTime.encode('task.at'), bytes.encode('task.data'), bytes.decode("params['data']")];

    // Assert
    expect(written, [
      'task.at.microsecondsSinceEpoch',
      'JobParams.bytesToJson(task.data)',
      "JobParams.bytesFromJson(params['data'])",
    ]);
  });

  test('bytes are written with the prefix the file imports fiber_services with', () {
    // Arrange
    const bytes = ValueCodec(kind: ValueKind.bytes, ownPrefix: 'jobs.');

    // Act
    final written = bytes.encode('task.data');

    // Assert
    expect(written, 'jobs.JobParams.bytesToJson(task.data)');
  });

  test('an enum is kept as the name of its value', () {
    // Arrange
    const codec = EnumCodec('Size');

    // Act
    final written = codec.encode('task.size');
    final read = codec.decode("params['size']");

    // Assert
    expect(written, 'task.size.name');
    expect(read, "Size.values.byName(params['size'] as String)");
  });

  test('an extension type over an enum is built back around it', () {
    // Arrange
    const codec = ExtensionCodec(
      typeName: 'Shirt',
      representation: 'size',
      wrapped: EnumCodec('Size'),
      isConstructible: true,
    );

    // Act
    final written = codec.encode('task.shirt');
    final read = codec.decode('json');

    // Assert
    expect(written, 'task.shirt.size.name');
    expect(read, 'Shirt(Size.values.byName(json as String))');
  });
}
