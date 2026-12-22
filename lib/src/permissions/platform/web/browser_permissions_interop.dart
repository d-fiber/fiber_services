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

import 'dart:js_interop';

import 'package:flutter/foundation.dart';

/// The parts of `navigator` the permissions use.
@internal
extension type JsPermissionsNavigator._(JSObject _) implements JSObject {
  /// The Permissions API, missing in old browsers.
  external JsPermissions? get permissions;

  /// The cameras and microphones, on a secure origin only.
  external JsMediaDevices? get mediaDevices;

  /// The location, missing when the browser has none.
  external JsGeolocation? get geolocation;
}

/// `navigator`, for the permissions.
@internal
@JS('navigator')
external JsPermissionsNavigator get permissionsNavigator;

/// The Permissions API.
@internal
extension type JsPermissions._(JSObject _) implements JSObject {
  /// The state of the permission [descriptor] names; rejects a name the
  /// browser does not know.
  external JSPromise<JsPermissionStatus> query(JsPermissionDescriptor descriptor);
}

/// The name of a permission to query.
@internal
extension type JsPermissionDescriptor._(JSObject _) implements JSObject {
  /// The descriptor of [name], such as `camera` or `geolocation`.
  external factory JsPermissionDescriptor({required String name});
}

/// The state of one permission, which tells each change.
@internal
extension type JsPermissionStatus._(JSObject _) implements JSObject {
  /// `granted`, `prompt` or `denied`.
  external String get state;

  /// Called on each change of [state].
  external JSFunction? get onchange;

  external set onchange(JSFunction? listener);
}

/// The cameras and microphones.
@internal
extension type JsMediaDevices._(JSObject _) implements JSObject {
  /// Asks for the devices of [constraints], which shows the dialog.
  external JSPromise<JsMediaStream> getUserMedia(JsMediaConstraints constraints);
}

/// What `getUserMedia` asks for.
@internal
extension type JsMediaConstraints._(JSObject _) implements JSObject {
  /// A camera when [video], a microphone when [audio].
  external factory JsMediaConstraints({required bool video, required bool audio});
}

/// The stream `getUserMedia` gives, stopped at once.
@internal
extension type JsMediaStream._(JSObject _) implements JSObject {
  /// Its tracks, each stopped so that the camera light goes off.
  external JSArray<JsMediaStreamTrack> getTracks();
}

/// One track of a [JsMediaStream].
@internal
extension type JsMediaStreamTrack._(JSObject _) implements JSObject {
  /// Stops the track.
  external void stop();
}

/// The location of the browser.
@internal
extension type JsGeolocation._(JSObject _) implements JSObject {
  /// Reads the position once, which shows the dialog, then calls [success]
  /// or [error].
  external void getCurrentPosition(JSFunction success, JSFunction error);
}

/// `Notification.permission`: `default`, `granted` or `denied`.
@internal
@JS('Notification.permission')
external String? get notificationPermission;

/// `Notification.requestPermission()`, which shows the dialog from a user
/// gesture only in most browsers.
@internal
@JS('Notification.requestPermission')
external JSPromise<JSString> requestNotificationPermission();
