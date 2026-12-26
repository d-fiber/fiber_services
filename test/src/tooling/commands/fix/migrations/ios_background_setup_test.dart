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

import 'dart:io';

import 'package:fiber_services/src/tooling/commands/fix/migrations/ios_background_setup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String _delegate = '''
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
''';

const String _plist = '''
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
\t<key>CFBundleName</key>
\t<string>app</string>
</dict>
</plist>
''';

/// A package in a new folder, with [files] by path.
Directory _package(Map<String, String> files) {
  final root = Directory.systemTemp.createTempSync('ios_setup');
  addTearDown(() => root.deleteSync(recursive: true));
  for (final MapEntry(key: path, value: content) in files.entries) {
    File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }
  return root;
}

void main() {
  test('the delegate registers the background tasks before it returns', () {
    // Act
    final updated = IosBackgroundSetup.withRegistration(_delegate);

    // Assert
    expect(updated, contains('import Flutter\nimport fiber_services\nimport UIKit'));
    expect(
      updated,
      contains(
        '    FiberServicesPlugin.registerBackgroundJobs { engine in\n'
        '      GeneratedPluginRegistrant.register(with: engine)\n'
        '    }\n'
        '    return super.application(',
      ),
    );
  });

  test('a delegate that registers them, or has no launch, stays as it is', () {
    // Arrange
    final registered = IosBackgroundSetup.withRegistration(_delegate)!;

    // Act
    final again = IosBackgroundSetup.withRegistration(registered);
    final other = IosBackgroundSetup.withRegistration('import Flutter\n');

    // Assert
    expect(again, isNull);
    expect(other, isNull);
  });

  test('the plist gets the background modes and the identifiers', () {
    // Act
    final updated = IosBackgroundSetup.withBackgroundKeys(_plist)!;

    // Assert
    expect(updated, contains('<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>fetch</string>'));
    expect(updated, contains(r'<string>$(PRODUCT_BUNDLE_IDENTIFIER).fiber.jobs.processing</string>'));
    expect(updated.trim(), endsWith('</dict>\n</plist>'));
    expect(IosBackgroundSetup.withBackgroundKeys(updated), isNull);
  });

  test('a mode the plist already lists is kept, and the missing one added', () {
    // Arrange
    final plist = _plist.replaceFirst(
      '</dict>',
      '\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>audio</string>\n\t\t<string>fetch</string>\n\t</array>\n</dict>',
    );

    // Act
    final updated = IosBackgroundSetup.withBackgroundKeys(plist)!;

    // Assert
    expect(
      updated,
      contains('<string>audio</string>\n\t\t<string>fetch</string>\n\t\t<string>processing</string>\n\t</array>'),
    );
    expect(RegExp('<key>UIBackgroundModes</key>').allMatches(updated), hasLength(1));
  });

  test('a package with background jobs sets up the iOS app above it', () {
    // Arrange
    final root = _package({
      'ios/Runner/AppDelegate.swift': _delegate,
      'ios/Runner/Info.plist': _plist,
      'services/lib/sync.dart': "@Job(name: 'sync', isBackground: true)\nfinal class Sync {}\n",
    });

    // Act
    final changed = IosBackgroundSetup(Directory(p.join(root.path, 'services'))).run();

    // Assert
    expect(changed, [p.join('..', 'ios', 'Runner', 'AppDelegate.swift'), p.join('..', 'ios', 'Runner', 'Info.plist')]);
    expect(
      File(p.join(root.path, 'ios/Runner/AppDelegate.swift')).readAsStringSync(),
      contains('registerBackgroundJobs'),
    );
  });

  test('a package without background jobs, or without an iOS app, changes nothing', () {
    // Arrange
    final withoutJobs = _package({
      'ios/Runner/AppDelegate.swift': _delegate,
      'lib/sync.dart': "@Job(name: 'sync')\nfinal class Sync {}\n",
    });
    final withoutApp = _package({'lib/sync.dart': "@Job(name: 'sync', isBackground: true)\nfinal class Sync {}\n"});
    final withoutLib = _package({'ios/Runner/AppDelegate.swift': _delegate});

    // Act
    final changes = [
      IosBackgroundSetup(withoutJobs).run(),
      IosBackgroundSetup(withoutApp).run(),
      IosBackgroundSetup(withoutLib).run(),
    ];

    // Assert
    expect(changes, everyElement(isEmpty));
    expect(File(p.join(withoutJobs.path, 'ios/Runner/AppDelegate.swift')).readAsStringSync(), _delegate);
  });
}
