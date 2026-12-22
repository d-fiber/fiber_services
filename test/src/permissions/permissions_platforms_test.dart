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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/gen/bridge/permissions/permissions.g.dart';
import 'package:fiber_services/src/permissions/platform/native_permissions_platform.dart';
import 'package:fiber_services/src/permissions/platform/permission_state.dart';
import 'package:fiber_services/src/permissions/platform/uncontrolled_permissions_platform.dart';
import 'package:flutter_test/flutter_test.dart';

const String _prefix = 'dev.flutter.pigeon.permissions.PermissionsHostApi';

PermissionStateMessage _state({
  required String kind,
  PermissionStatusMessage status = PermissionStatusMessage.granted,
  bool isPrecise = false,
}) => PermissionStateMessage(
  kind: kind,
  status: status,
  isRationaleNeeded: false,
  isPrecise: isPrecise,
  isAlways: false,
  isWriteOnly: false,
  isSetUp: true,
);

/// Answers [method] like the native code with [reply], and keeps the
/// arguments of each call in [calls].
void _answer(WidgetTester tester, {required String method, required Object? reply, List<Object?>? calls}) {
  const codec = PermissionsHostApi.pigeonChannelCodec;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMessageHandler('$_prefix.$method', (message) async {
    calls?.add(codec.decodeMessage(message));
    return codec.encodeMessage(<Object?>[reply]);
  });
  addTearDown(() => messenger.setMockMessageHandler('$_prefix.$method', null));
}

void main() {
  testWidgets('a read gives the state the native code sends', (tester) async {
    // Arrange
    _answer(
      tester,
      method: 'read',
      reply: _state(kind: 'location', status: PermissionStatusMessage.limited, isPrecise: true),
    );
    final platform = NativePermissionsPlatform();

    // Act
    final state = await platform.read(PermissionKind.location);

    // Assert
    expect(state.status, PermissionStatus.limited);
    expect(state.precision, LocationPrecision.precise);
    expect(state.isSetUp, isTrue);
  });

  testWidgets('a request sends its options to the native code', (tester) async {
    // Arrange
    final calls = <Object?>[];
    _answer(
      tester,
      method: 'request',
      reply: _state(kind: 'bluetooth'),
      calls: calls,
    );
    final platform = NativePermissionsPlatform();

    // Act
    final state = await platform.request(
      const PermissionRequest(kind: PermissionKind.bluetooth, uses: [BluetoothUse.scan]),
    );

    // Assert
    expect(state.status, PermissionStatus.granted);
    final sent = (calls.single! as List<Object?>).single! as PermissionRequestMessage;
    expect(sent.kind, 'bluetooth');
    expect(sent.uses, ['scan']);
  });

  testWidgets('selecting more photos and opening the settings reach the native code', (tester) async {
    // Arrange
    _answer(
      tester,
      method: 'selectMore',
      reply: _state(kind: 'photos'),
    );
    _answer(tester, method: 'openSettings', reply: true);
    _answer(tester, method: 'follow', reply: null);
    final platform = NativePermissionsPlatform()..follow([PermissionKind.photos]);

    // Act
    final state = await platform.selectMore(PermissionKind.photos);
    final isOpened = await platform.openSettings(kind: PermissionKind.photos);

    // Assert
    expect(state.status, PermissionStatus.granted);
    expect(isOpened, isTrue);
  });

  testWidgets('a change the native code sends reaches the stream', (tester) async {
    // Arrange
    _answer(tester, method: 'follow', reply: null);
    final platform = NativePermissionsPlatform()..follow([PermissionKind.camera]);
    final changes = <PermissionState>[];
    final subscription = platform.changes.listen(changes.add);
    addTearDown(subscription.cancel);

    // Act
    platform.changed([_state(kind: 'camera', status: PermissionStatusMessage.permanentlyDenied)]);
    await tester.pump();

    // Assert
    expect(changes.single.kind, PermissionKind.camera);
    expect(changes.single.status, PermissionStatus.permanentlyDenied);
  });

  testWidgets('when the native code fails, a permission is not determined and nothing opens', (tester) async {
    // Arrange
    const codec = PermissionsHostApi.pigeonChannelCodec;
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final method in ['read', 'openSettings']) {
      messenger.setMockMessageHandler(
        '$_prefix.$method',
        (message) async => codec.encodeMessage(<Object?>['failed', 'The native code failed.', null]),
      );
      addTearDown(() => messenger.setMockMessageHandler('$_prefix.$method', null));
    }
    final platform = NativePermissionsPlatform();

    // Act
    final state = await platform.read(PermissionKind.camera);
    final isOpened = await platform.openSettings();

    // Assert
    expect(state.status, PermissionStatus.notDetermined);
    expect(isOpened, isFalse);
  });

  test('a desktop outside a sandbox grants every permission and opens nothing', () async {
    // Arrange
    const platform = UncontrolledPermissionsPlatform();
    platform.follow([PermissionKind.camera]);

    // Act
    final read = await platform.read(PermissionKind.camera);
    final asked = await platform.request(const PermissionRequest(kind: PermissionKind.microphone));
    final selected = await platform.selectMore(PermissionKind.photos);
    final isOpened = await platform.openSettings();

    // Assert
    expect([read.status, asked.status, selected.status], everyElement(PermissionStatus.granted));
    expect(isOpened, isFalse);
    expect(await platform.changes.isEmpty, isTrue);
  });
}
