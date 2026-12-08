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

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The prefix of every channel of the Pigeon bridges of this package.
const String pigeonPrefix = 'dev.flutter.pigeon.daemon';

/// Answers one message of a host channel, the way the native code would.
typedef HostAnswer = Future<ByteData?> Function(ByteData? message);

/// A value the codec of [RawCodec] writes as the custom type [type]
/// followed by [payload], to build messages a real codec would refuse.
final class RawCustom {
  /// The type byte of the value.
  final int type;

  /// What follows the type byte.
  final Object? payload;

  /// A custom value of [type] carrying [payload].
  const RawCustom({required this.type, required this.payload});
}

/// A codec writing [RawCustom] values as they are, for messages a newer or
/// broken native side could send.
final class RawCodec extends StandardMessageCodec {
  /// The codec.
  const RawCodec();

  @override
  void writeValue(WriteBuffer buffer, Object? value) {
    if (value is RawCustom) {
      buffer.putUint8(value.type);
      writeValue(buffer, value.payload);
    } else {
      super.writeValue(buffer, value);
    }
  }
}

/// A binary messenger standing for the native code: each host channel is
/// answered by the test, and the Flutter APIs the Dart side registers can
/// be called with [deliver].
final class FakeMessenger implements BinaryMessenger {
  final Map<String, HostAnswer> _hosts = {};
  final Map<String, MessageHandler> _receivers = {};

  /// Every host channel called, in order, without the prefix.
  final List<String> sent = [];

  /// Every message sent to a host channel, in order, decoded with the
  /// codec given to [answer].
  final Map<String, List<Object?>> arguments = {};

  /// Answers [channel] with [value], encoded by [codec].
  void answer({
    required String channel,
    required Object? value,
    required MessageCodec<Object?> codec,
  }) => answerWith(
    channel: channel,
    answer: (message) async {
      arguments
          .putIfAbsent(channel, () => [])
          .add(codec.decodeMessage(message));
      return codec.encodeMessage(<Object?>[value]);
    },
  );

  /// Answers [channel] with a platform error of [code].
  void fail({required String channel, required String code}) => answerWith(
    channel: channel,
    answer: (message) async => const StandardMessageCodec().encodeMessage(
      <Object?>[code, 'failed on purpose', null],
    ),
  );

  /// Answers [channel] with [answer].
  void answerWith({required String channel, required HostAnswer answer}) =>
      _hosts['$pigeonPrefix.$channel'] = answer;

  /// Whether the Dart side listens to [channel].
  bool hasReceiver(String channel) =>
      _receivers.containsKey('$pigeonPrefix.$channel');

  /// Sends [message], encoded by [codec], to the Flutter API of [channel],
  /// as the native code does. Completes with `null` when nothing listens.
  Future<ByteData?> deliver({
    required String channel,
    required Object? message,
    required MessageCodec<Object?> codec,
  }) => deliverRaw(channel: channel, message: codec.encodeMessage(message));

  /// Sends the bytes [message] to the Flutter API of [channel].
  Future<ByteData?> deliverRaw({
    required String channel,
    required ByteData? message,
  }) async {
    final receiver = _receivers['$pigeonPrefix.$channel'];
    if (receiver == null) return null;
    return receiver(message);
  }

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    sent.add(channel.substring(pigeonPrefix.length + 1));
    final host = _hosts[channel];
    if (host == null) return Future<ByteData?>.value();
    return host(message);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) {
    if (handler == null) {
      _receivers.remove(channel);
    } else {
      _receivers[channel] = handler;
    }
  }

  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    PlatformMessageResponseCallback? callback,
  ) async {
    callback?.call(await deliverRaw(channel: channel, message: data));
  }
}

/// Collects every error reported to `FlutterError.onError` until the end
/// of the test.
List<FlutterErrorDetails> collectFlutterErrors() {
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  addTearDown(() => FlutterError.onError = previous);
  return errors;
}
