/// What the native files of an app need for one permission and one of its
/// variants, the table `fiber build` reads in `lib/gen/permissions.json`.
///
/// The CLI cannot import fiber_services, so each package carries the table
/// of the permissions it uses: a new version of fiber_services that needs
/// another key brings it to the CLI without a new CLI.
final class NativeNeeds {
  /// The `<uses-permission>` of `AndroidManifest.xml`.
  final List<Map<String, Object?>> android;

  /// The usage keys of the `Info.plist` of iOS and macOS.
  final List<Map<String, Object?>> apple;

  /// The entitlements of the macOS sandbox, set to true.
  final List<String> entitlements;

  /// The needs of one variant.
  const NativeNeeds({
    this.android = const <Map<String, Object?>>[],
    this.apple = const <Map<String, Object?>>[],
    this.entitlements = const <String>[],
  });

  /// The needs of [kind] used with [variants], an empty variant list being
  /// a read.
  factory NativeNeeds.of({required String kind, required List<String> variants}) {
    final parts = [_base[kind] ?? const NativeNeeds(), for (final variant in variants) ?_variants['$kind/$variant']];
    return NativeNeeds(
      android: [for (final part in parts) ...part.android],
      apple: [for (final part in parts) ...part.apple],
      entitlements: [for (final part in parts) ...part.entitlements],
    );
  }

  static Map<String, Object?> _android(String name, {int? maxSdkVersion, String? usesPermissionFlags}) => {
    'name': 'android.permission.$name',
    'maxSdkVersion': ?maxSdkVersion,
    'usesPermissionFlags': ?usesPermissionFlags,
  };

  static Map<String, Object?> _apple(
    String key, {
    required String text,
    List<String> platforms = const ['ios', 'macos'],
    String? entry,
  }) => {'key': key, 'text': text, 'platforms': platforms, 'entry': ?entry};

  static String _entitlement(String name) => 'com.apple.security.$name';

  static final Map<String, NativeNeeds> _base = {
    'camera': NativeNeeds(
      android: [_android('CAMERA')],
      apple: [_apple('NSCameraUsageDescription', text: 'camera_reason')],
      entitlements: [_entitlement('device.camera')],
    ),
    'microphone': NativeNeeds(
      android: [_android('RECORD_AUDIO')],
      apple: [_apple('NSMicrophoneUsageDescription', text: 'microphone_reason')],
      entitlements: [_entitlement('device.audio-input')],
    ),
    'location': NativeNeeds(
      android: [_android('ACCESS_COARSE_LOCATION')],
      apple: [
        _apple('NSLocationWhenInUseUsageDescription', text: 'location_reason'),
        _apple('NSLocationUsageDescription', text: 'location_reason', platforms: const ['macos']),
      ],
      entitlements: [_entitlement('personal-information.location')],
    ),
    'photos': NativeNeeds(
      android: [
        _android('READ_MEDIA_IMAGES'),
        _android('READ_MEDIA_VIDEO'),
        _android('READ_MEDIA_VISUAL_USER_SELECTED'),
        _android('READ_EXTERNAL_STORAGE', maxSdkVersion: 32),
      ],
      apple: [_apple('NSPhotoLibraryUsageDescription', text: 'photos_reason')],
      entitlements: [_entitlement('personal-information.photos-library')],
    ),
    'savePhotos': NativeNeeds(
      android: [_android('WRITE_EXTERNAL_STORAGE', maxSdkVersion: 28)],
      apple: [_apple('NSPhotoLibraryAddUsageDescription', text: 'save_photos_reason')],
      entitlements: [_entitlement('personal-information.photos-library')],
    ),
    'audioFiles': NativeNeeds(
      android: [_android('READ_MEDIA_AUDIO'), _android('READ_EXTERNAL_STORAGE', maxSdkVersion: 32)],
    ),
    'notifications': NativeNeeds(android: [_android('POST_NOTIFICATIONS')]),
    'contacts': NativeNeeds(
      android: [_android('READ_CONTACTS')],
      apple: [_apple('NSContactsUsageDescription', text: 'contacts_reason')],
      entitlements: [_entitlement('personal-information.addressbook')],
    ),
    'calendar': NativeNeeds(entitlements: [_entitlement('personal-information.calendars')]),
    'reminders': NativeNeeds(
      apple: [
        _apple('NSRemindersFullAccessUsageDescription', text: 'reminders_reason'),
        _apple('NSRemindersUsageDescription', text: 'reminders_reason'),
      ],
      entitlements: [_entitlement('personal-information.calendars')],
    ),
    'bluetooth': NativeNeeds(
      android: [
        _android('BLUETOOTH', maxSdkVersion: 30),
        _android('BLUETOOTH_ADMIN', maxSdkVersion: 30),
        _android('ACCESS_FINE_LOCATION', maxSdkVersion: 30),
      ],
      apple: [_apple('NSBluetoothAlwaysUsageDescription', text: 'bluetooth_reason')],
      entitlements: [_entitlement('device.bluetooth')],
    ),
    'motion': NativeNeeds(
      android: [_android('ACTIVITY_RECOGNITION')],
      apple: [
        _apple('NSMotionUsageDescription', text: 'motion_reason', platforms: const ['ios']),
      ],
    ),
    'speech': NativeNeeds(apple: [_apple('NSSpeechRecognitionUsageDescription', text: 'speech_reason')]),
    'tracking': NativeNeeds(
      apple: [
        _apple('NSUserTrackingUsageDescription', text: 'tracking_reason', platforms: const ['ios']),
      ],
    ),
    'biometrics': NativeNeeds(
      android: [_android('USE_BIOMETRIC')],
      apple: [
        _apple('NSFaceIDUsageDescription', text: 'biometrics_reason', platforms: const ['ios']),
      ],
    ),
    'exactAlarm': NativeNeeds(android: [_android('SCHEDULE_EXACT_ALARM')]),
  };

  static final Map<String, NativeNeeds> _variants = {
    'location/precise': NativeNeeds(
      android: [_android('ACCESS_FINE_LOCATION')],
      apple: [
        _apple(
          'NSLocationTemporaryUsageDescriptionDictionary',
          text: 'location_precise_reason',
          platforms: const ['ios'],
          entry: 'FiberPrecise',
        ),
      ],
    ),
    'location/always': NativeNeeds(
      android: [_android('ACCESS_BACKGROUND_LOCATION')],
      apple: [
        _apple(
          'NSLocationAlwaysAndWhenInUseUsageDescription',
          text: 'location_always_reason',
          platforms: const ['ios'],
        ),
      ],
    ),
    'calendar/full': NativeNeeds(
      android: [_android('READ_CALENDAR'), _android('WRITE_CALENDAR')],
      apple: [
        _apple('NSCalendarsFullAccessUsageDescription', text: 'calendar_reason'),
        _apple('NSCalendarsUsageDescription', text: 'calendar_reason'),
      ],
    ),
    'calendar/writeOnly': NativeNeeds(
      android: [_android('WRITE_CALENDAR')],
      apple: [_apple('NSCalendarsWriteOnlyAccessUsageDescription', text: 'calendar_reason')],
    ),
    'bluetooth/scan': NativeNeeds(android: [_android('BLUETOOTH_SCAN', usesPermissionFlags: 'neverForLocation')]),
    'bluetooth/connect': NativeNeeds(android: [_android('BLUETOOTH_CONNECT')]),
    'bluetooth/advertise': NativeNeeds(android: [_android('BLUETOOTH_ADVERTISE')]),
  };
}
