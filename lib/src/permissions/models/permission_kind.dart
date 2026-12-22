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

/// A permission a service can read and ask for, one per member of
/// `Permissions`.
enum PermissionKind {
  /// The camera.
  camera,

  /// The microphone.
  microphone,

  /// The location of the device, approximate or precise, while the app is
  /// used or always.
  location,

  /// Reading the photos and videos.
  photos,

  /// Adding photos and videos to the library, without reading it.
  savePhotos,

  /// Reading the audio files (Android).
  audioFiles,

  /// Showing notifications.
  notifications,

  /// Reading the contacts.
  contacts,

  /// The calendar, in full or for writing only.
  calendar,

  /// The reminders (Apple).
  reminders,

  /// Bluetooth devices: scanning, connecting, advertising.
  bluetooth,

  /// The motion and fitness activity.
  motion,

  /// Speech recognition (Apple).
  speech,

  /// Tracking across the apps of other companies (Apple).
  tracking,

  /// Face ID (iOS); biometrics are granted by the declaration on Android.
  biometrics,

  /// Alarms at an exact time (Android).
  exactAlarm;

  /// The id of its reason in the group `permissions` of the strings of the
  /// app, in snake case: `camera_reason`, `save_photos_reason`.
  String get reasonId => '${name.replaceAllMapped(RegExp('[A-Z]'), (match) => '_${match[0]!.toLowerCase()}')}_reason';

  /// The kind named [name], as the native code and the build write it.
  ///
  /// Throws an [ArgumentError] when no kind has that name.
  static PermissionKind named(String name) => PermissionKind.values.byName(name);
}
