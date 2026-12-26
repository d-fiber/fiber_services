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

@Timeout(Duration(seconds: 90))
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'support/service_fixture.dart';

String _scanService(String members) => serviceFile(
  body:
      '''
abstract interface class ScanService {}

@Service()
final class ScanServiceImpl extends ServiceImpl implements ScanService {
$members
}
''',
);

List<Map<String, Object?>> _permissionsOf(BuildOutcome outcome) =>
    ((jsonDecode(outcome.permissions!) as Map<String, Object?>)['permissions']! as List<Object?>)
        .map((permission) => permission! as Map<String, Object?>)
        .toList();

List<String> _androidOf(Map<String, Object?> permission) => (permission['android']! as List<Object?>)
    .map((entry) => (entry! as Map<String, Object?>)['name']! as String)
    .toList();

List<String> _appleOf(Map<String, Object?> permission) =>
    (permission['apple']! as List<Object?>).map((entry) => (entry! as Map<String, Object?>)['key']! as String).toList();

void main() {
  late ServiceFixture fixture;

  setUpAll(() async => fixture = await ServiceFixture.create());
  tearDownAll(() => fixture.dispose());

  group('permissions', () {
    test('each permission a service reads or asks is listed with what the native files need', () async {
      // Arrange
      final files = {
        'scan_service.dart': _scanService('''
  Observable<PermissionStatus> get camera => permissions.camera.status;

  Future<PermissionStatus> allowCamera() => permissions.camera.request();
'''),
      };

      // Act
      final outcome = await fixture.build(scenario: 'permissions_read', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty);
      final camera = _permissionsOf(outcome).single;
      expect(camera['kind'], 'camera');
      expect(camera['uses'], hasLength(2));
      expect(_androidOf(camera), ['android.permission.CAMERA']);
      expect(_appleOf(camera), ['NSCameraUsageDescription']);
      expect(camera['entitlements'], ['com.apple.security.device.camera']);
      expect(outcome.code, contains('permissions: const [PermissionKind.camera],'));
    });

    test('the options of a request add the variants they need', () async {
      // Arrange
      final files = {
        'scan_service.dart': _scanService('''
  Future<PermissionStatus> near() => permissions.location.request(precision: .approximate);

  Future<PermissionStatus> track() => permissions.location.request(use: .always);

  Future<PermissionStatus> plan() => permissions.calendar.request(access: .writeOnly);

  Future<PermissionStatus> beacon() => permissions.bluetooth.request(uses: const [BluetoothUse.advertise]);
'''),
      };

      // Act
      final outcome = await fixture.build(scenario: 'permissions_options', files: files);

      // Assert
      expect(outcome.error, isNull);
      expect(outcome.compileErrors, isEmpty);
      final permissions = {for (final permission in _permissionsOf(outcome)) permission['kind']: permission};
      expect(permissions.keys, ['bluetooth', 'calendar', 'location']);
      expect(permissions['location']!['variants'], ['always', 'approximate', 'precise']);
      expect(_androidOf(permissions['location']!), contains('android.permission.ACCESS_BACKGROUND_LOCATION'));
      expect(_appleOf(permissions['location']!), contains('NSLocationAlwaysAndWhenInUseUsageDescription'));
      expect(_appleOf(permissions['calendar']!), ['NSCalendarsWriteOnlyAccessUsageDescription']);
      expect(_androidOf(permissions['bluetooth']!), contains('android.permission.BLUETOOTH_ADVERTISE'));
      expect(_androidOf(permissions['bluetooth']!), isNot(contains('android.permission.BLUETOOTH_SCAN')));
    });

    test('a part passed to request needs what request needs without options', () async {
      // Arrange
      final files = {
        'scan_service.dart': _scanService('''
  Future<List<PermissionStatus>> allowAll() => permissions.request([permissions.location, permissions.camera]);
'''),
      };

      // Act
      final outcome = await fixture.build(scenario: 'permissions_all', files: files);

      // Assert
      expect(outcome.error, isNull);
      final location = _permissionsOf(outcome).firstWhere((permission) => permission['kind'] == 'location');
      expect(location['variants'], ['precise']);
    });

    test('permissions kept in a variable stops the build', () async {
      // Arrange
      final files = {
        'scan_service.dart': _scanService('''
  Future<PermissionStatus> allow() {
    final all = permissions;
    return all.camera.request();
  }
'''),
      };

      // Act
      final outcome = await fixture.build(scenario: 'permissions_kept', files: files);

      // Assert
      expect(outcome.error, contains('must be read as `permissions.<permission>`'));
    });

    test('an option that is not a constant stops the build', () async {
      // Arrange
      final files = {
        'scan_service.dart': _scanService('''
  Future<PermissionStatus> track({required LocationUse use}) => permissions.location.request(use: use);
'''),
      };

      // Act
      final outcome = await fixture.build(scenario: 'permissions_dynamic', files: files);

      // Assert
      expect(outcome.error, contains('must be constants'));
    });

    test('a package without permissions writes no permissions.json and passes none to the start', () async {
      // Arrange
      final files = {'scan_service.dart': _scanService('  int get count => 1;')};

      // Act
      final outcome = await fixture.build(scenario: 'permissions_none', files: files);

      // Assert
      expect(outcome.permissions, isNull);
      expect(outcome.code, isNot(contains('permissions:')));
    });
  });
}
