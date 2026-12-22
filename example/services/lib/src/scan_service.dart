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

/// The camera and the location a scan of a parcel needs: their status, as
/// it changes, and the requests that show the dialogs of the system.
///
/// ```dart
/// if (Services.scan.camera.value == PermissionStatus.notDetermined) {
///   await Services.scan.allowCamera();
/// }
/// ```
abstract interface class ScanService {
  /// Whether the camera can be used, now and as it changes.
  Observable<PermissionStatus> get camera;

  /// Whether the screen should explain why it needs the camera before it
  /// asks.
  Observable<bool> get isCameraRationaleNeeded;

  /// Asks for the camera, when the user did not answer yet.
  Future<PermissionStatus> allowCamera();

  /// Asks for the approximate location, enough to find the nearest locker.
  Future<PermissionStatus> allowLocation();

  /// Opens the settings of the camera, where the user can change a refusal.
  Future<bool> openCameraSettings();
}

@Service()
final class ScanServiceImpl extends ServiceImpl implements ScanService {
  @override
  Observable<PermissionStatus> get camera => readCamera();

  @override
  Observable<bool> get isCameraRationaleNeeded => readCameraRationale();

  @override
  Future<PermissionStatus> allowCamera() => requestCamera();

  @override
  Future<PermissionStatus> allowLocation() => requestApproximateLocation();

  @override
  Future<bool> openCameraSettings() => openSettingsOfCamera();
}

extension on ScanServiceImpl {
  Observable<PermissionStatus> readCamera() => permissions.camera.status;

  Observable<bool> readCameraRationale() => permissions.camera.isRationaleNeeded;

  Future<PermissionStatus> requestCamera() => permissions.camera.request();

  Future<PermissionStatus> requestApproximateLocation() => permissions.location.request(precision: .approximate);

  Future<bool> openSettingsOfCamera() => permissions.camera.openSettings();
}
