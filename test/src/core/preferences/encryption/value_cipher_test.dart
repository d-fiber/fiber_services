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

import 'package:fiber_database/database.dart';
import 'package:fiber_services/src/core/preferences/encryption/value_cipher.dart';
import 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/macs/poly1305.dart';
import 'package:pointycastle/stream/chacha20poly1305.dart';
import 'package:pointycastle/stream/chacha7539.dart';

Uint8List _hex(String hex) {
  final digits = hex.replaceAll(' ', '');
  return Uint8List.fromList([
    for (var index = 0; index < digits.length; index += 2)
      int.parse(digits.substring(index, index + 2), radix: 16),
  ]);
}

String _flipBit({required String stored, required int byte}) {
  final bytes = base64Url.decode(stored.substring(ValueCipher.prefix.length));
  bytes[byte] ^= 1;
  return '${ValueCipher.prefix}${base64Url.encode(bytes)}';
}

void main() {
  final cipher = ValueCipher(DatabaseKey.generate());

  test('the primitive gives the cipher text of RFC 8439', () {
    // Arrange
    final engine = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305())
      ..init(
        true,
        AEADParameters(
          KeyParameter(
            _hex(
              '808182838485868788898a8b8c8d8e8f'
              '909192939495969798999a9b9c9d9e9f',
            ),
          ),
          128,
          _hex('070000004041424344454647'),
          _hex('50515253c0c1c2c3c4c5c6c7'),
        ),
      );
    final input = utf8.encode(
      "Ladies and Gentlemen of the class of '99: If I could offer you only "
      'one tip for the future, sunscreen would be it.',
    );
    final output = Uint8List(engine.getOutputSize(input.length));

    // Act
    final written = engine.processBytes(input, 0, input.length, output, 0);
    engine.doFinal(output, written);

    // Assert
    expect(
      output,
      _hex(
        'd31a8d34648e60db7b86afbc53ef7ec2a4aded51296e08fea9e2b5a736ee62d6'
        '3dbea45e8ca9671282fafb69da92728b1a71de0a9e060b2905d6a5b67ecd3b36'
        '92ddbd7f2d778b8c9803aee328091b58fab324e4fad675945585808b4831d7bc'
        '3ff4def08e4b7a9de576d26586cec64b6116'
        '1ae10b594f09e26a7e902ecbd0600691',
      ),
    );
  });

  test('a value encrypted is decrypted back', () {
    // Arrange
    const json = '{"name":"Ada Lovelace","pin":[1,2,3,4]}';

    // Act
    final stored = cipher.encrypt(
      key: const PreferenceKey('profile'),
      json: json,
    );

    // Assert
    expect(
      cipher.decrypt(key: const PreferenceKey('profile'), stored: stored),
      json,
    );
  });

  test('the stored text is marked and holds nothing of the value', () {
    // Arrange
    const json = '"correct horse battery staple"';

    // Act
    final stored = cipher.encrypt(
      key: const PreferenceKey('password'),
      json: json,
    );

    // Assert
    expect(stored, startsWith(ValueCipher.prefix));
    expect(ValueCipher.isEncrypted(stored), isTrue);
    expect(stored, isNot(contains('horse')));
    expect(() => jsonDecode(stored), throwsFormatException);
  });

  test('no JSON text is taken for an encrypted text', () {
    // Arrange
    const texts = ['"encrypted:v1:abc"', 'true', '1', '[]', '{}', 'null'];

    // Act
    final encrypted = texts.where(ValueCipher.isEncrypted);

    // Assert
    expect(encrypted, isEmpty);
  });

  test('each write of the same value gets a nonce of its own', () {
    // Arrange
    const count = 1000;

    // Act
    final nonces = {
      for (var index = 0; index < count; index++)
        base64Url
            .decode(
              cipher
                  .encrypt(key: const PreferenceKey('token'), json: '"same"')
                  .substring(ValueCipher.prefix.length),
            )
            .sublist(0, 12)
            .join(','),
    };

    // Assert
    expect(nonces, hasLength(count));
  });

  test('a text moved to another key fails its authentication', () {
    // Arrange
    final stored = cipher.encrypt(
      key: const PreferenceKey('pin'),
      json: '"1234"',
    );

    // Act
    final moved = cipher.decrypt(
      key: const PreferenceKey('theme'),
      stored: stored,
    );

    // Assert
    expect(moved, isNull);
  });

  test('a text changed by one bit fails its authentication', () {
    // Arrange
    final stored = cipher.encrypt(
      key: const PreferenceKey('pin'),
      json: '"1234"',
    );
    const bytes = [0, 11, 12, 17, 33];

    // Act
    final changed = [
      for (final byte in bytes)
        cipher.decrypt(
          key: const PreferenceKey('pin'),
          stored: _flipBit(stored: stored, byte: byte),
        ),
    ];

    // Assert
    expect(changed, everyElement(isNull));
  });

  test('a text of another key cannot be decrypted', () {
    // Arrange
    final stored = cipher.encrypt(
      key: const PreferenceKey('pin'),
      json: '"1234"',
    );
    final other = ValueCipher(DatabaseKey.generate());

    // Act
    final decrypted = other.decrypt(
      key: const PreferenceKey('pin'),
      stored: stored,
    );

    // Assert
    expect(decrypted, isNull);
  });

  test('a text that is not of the format reads nothing', () {
    // Arrange
    const texts = [
      '"1234"',
      ValueCipher.prefix,
      '${ValueCipher.prefix}AAAA',
      '${ValueCipher.prefix}not base64!',
    ];

    // Act
    final decrypted = [
      for (final text in texts)
        cipher.decrypt(key: const PreferenceKey('pin'), stored: text),
    ];

    // Assert
    expect(decrypted, everyElement(isNull));
  });

  group('padding', () {
    test('a length is padded to a power of two from 16 bytes to 4 KiB', () {
      // Arrange
      const lengths = [0, 1, 16, 17, 32, 33, 100, 1000, 2049, 4096];

      // Act
      final padded = [
        for (final length in lengths) ValueCipher.paddedLength(length),
      ];

      // Assert
      expect(padded, [16, 16, 16, 32, 32, 64, 128, 1024, 4096, 4096]);
    });

    test('beyond 4 KiB a length is padded to the next KiB', () {
      // Arrange
      const lengths = [4097, 5000, 5120, 5121, 1000000];

      // Act
      final padded = [
        for (final length in lengths) ValueCipher.paddedLength(length),
      ];

      // Assert
      expect(padded, [5120, 5120, 5120, 6144, 1000448]);
    });

    test('values of one bucket give texts of the same length', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());
      const key = PreferenceKey('token');
      final short = jsonEncode('a' * 18);
      final long = jsonEncode('a' * 30);

      // Act
      final first = cipher.encrypt(key: key, json: short);
      final second = cipher.encrypt(key: key, json: long);

      // Assert
      expect(first.length, second.length);
      expect(cipher.decrypt(key: key, stored: first), short);
      expect(cipher.decrypt(key: key, stored: second), long);
    });

    test('a value of every length around the buckets opens back', () {
      // Arrange
      final cipher = ValueCipher(DatabaseKey.generate());
      const key = PreferenceKey('k');
      final texts = [
        for (final length in [14, 15, 16, 30, 31, 62, 4094, 4095, 4096, 5200])
          jsonEncode('x' * length),
      ];

      // Act
      final opened = [
        for (final json in texts)
          cipher.decrypt(
            key: key,
            stored: cipher.encrypt(key: key, json: json),
          ),
      ];

      // Assert
      expect(opened, texts);
    });
  });
}
