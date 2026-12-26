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
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_database/fiber_database.dart';
import 'package:fiber_services/src/preferences/key/preference_key.dart';
import 'package:meta/meta.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/macs/poly1305.dart';
import 'package:pointycastle/stream/chacha20poly1305.dart';
import 'package:pointycastle/stream/chacha7539.dart';

/// Encrypts the JSON text of a preference with a secret of 256 bits, and
/// decrypts it back.
///
/// The same value never gives the same text twice, and a text moved to
/// another key or changed in any way is refused instead of being read. The
/// JSON is padded with spaces first, to the next power of two from 16
/// bytes up to 4 KiB, and to the next KiB beyond, so that the length of a
/// text does not tell a `true` from a `false`, a PIN of four digits from
/// one of eight, or a token from a slightly longer one. An
/// encrypted text starts with [prefix], which JSON never does, so a stored
/// text says by itself whether it is encrypted.
@internal
final class ValueCipher {
  /// The start of every encrypted text, with the version of the format.
  static const String prefix = 'encrypted:v1:';

  /// The length of a nonce, 96 bits.
  static const int _nonceLength = 12;

  /// The length of the authentication tag, 128 bits.
  static const int _tagBits = 128;

  /// The smallest padded length, which every short value takes.
  static const int _smallest = 16;

  /// The largest padded length that is a power of two; a longer value is
  /// padded to a multiple of [_large] instead.
  static const int _largest = 4096;

  /// The bytes a value longer than [_largest] is padded to a multiple of.
  static const int _large = 1024;

  /// The space JSON allows after a value, which pads it.
  static const int _space = 0x20;
  static final Random _random = Random.secure();
  final KeyParameter _secret;

  /// The cipher of [secret], the key that encrypts the values.
  ValueCipher(DatabaseKey secret) : _secret = KeyParameter(_bytesOf(secret.hex));

  /// Whether [stored] is a text this cipher wrote, rather than JSON.
  static bool isEncrypted(String stored) => stored.startsWith(prefix);

  /// [json], the value of the preference of [key], encrypted.
  String encrypt({required PreferenceKey key, required String json}) {
    final nonce = _newNonce();
    final sealed = _seal(key: key, nonce: nonce, input: _padded(utf8.encode(json)));
    return '$prefix${base64Url.encode([...nonce, ...sealed])}';
  }

  /// The JSON text that [stored], kept under [key], holds, `null` when it
  /// is not a text of this format or fails its authentication: written
  /// with another secret, under another key, or changed since.
  String? decrypt({required PreferenceKey key, required String stored}) {
    if (!isEncrypted(stored)) return null;
    try {
      final bytes = base64Url.decode(stored.substring(prefix.length));
      final opened = _open(
        key: key,
        nonce: Uint8List.sublistView(bytes, 0, _nonceLength),
        input: Uint8List.sublistView(bytes, _nonceLength),
      );
      return utf8.decode(_unpadded(opened));
    } on Object {
      return null;
    }
  }

  /// [input] encrypted under [key] with [nonce], followed by its tag.
  Uint8List _seal({required PreferenceKey key, required Uint8List nonce, required Uint8List input}) {
    final cipher = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305())..init(true, _parameters(key: key, nonce: nonce));
    return _processed(cipher: cipher, input: input);
  }

  /// [input], encrypted under [key] with [nonce], decrypted once its tag
  /// is checked; throws when the tag does not match.
  Uint8List _open({required PreferenceKey key, required Uint8List nonce, required Uint8List input}) {
    final cipher = ChaCha20Poly1305(ChaCha7539Engine(), Poly1305())..init(false, _parameters(key: key, nonce: nonce));
    return _processed(cipher: cipher, input: input);
  }

  /// The parameters of the cipher for the value of [key] under [nonce]:
  /// the key is authenticated along with the value.
  AEADParameters _parameters({required PreferenceKey key, required Uint8List nonce}) =>
      AEADParameters(_secret, _tagBits, nonce, utf8.encode(key));

  static Uint8List _processed({required ChaCha20Poly1305 cipher, required Uint8List input}) {
    final output = Uint8List(cipher.getOutputSize(input.length));
    final written = cipher.processBytes(input, 0, input.length, output, 0);
    final total = written + cipher.doFinal(output, written);
    return Uint8List.sublistView(output, 0, total);
  }

  static Uint8List _padded(Uint8List bytes) {
    final length = paddedLength(bytes.length);
    return Uint8List(length)
      ..setRange(0, bytes.length, bytes)
      ..fillRange(bytes.length, length, _space);
  }

  /// The length a value of [length] bytes is padded to: the next power of
  /// two from 16 bytes up to 4 KiB, then the next multiple of 1 KiB.
  ///
  /// ```dart
  /// ValueCipher.paddedLength(4); // 16
  /// ValueCipher.paddedLength(17); // 32
  /// ValueCipher.paddedLength(5000); // 5120
  /// ```
  @visibleForTesting
  static int paddedLength(int length) {
    if (length > _largest) return (length + _large - 1) ~/ _large * _large;
    var padded = _smallest;
    while (padded < length) {
      padded *= 2;
    }
    return padded;
  }

  /// [bytes] without the spaces that end them. JSON never ends with a
  /// space, so a text written before the padding opens the same.
  static Uint8List _unpadded(Uint8List bytes) {
    var end = bytes.length;
    while (end > 0 && bytes[end - 1] == _space) {
      end--;
    }
    return Uint8List.sublistView(bytes, 0, end);
  }

  static Uint8List _newNonce() =>
      Uint8List.fromList([for (var index = 0; index < _nonceLength; index++) _random.nextInt(256)]);

  static Uint8List _bytesOf(String hex) => Uint8List.fromList([
    for (var index = 0; index < hex.length; index += 2) int.parse(hex.substring(index, index + 2), radix: 16),
  ]);
}
