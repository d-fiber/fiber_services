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

import 'package:path/path.dart' as p;

/// Adds what iOS needs to wake an app for its background jobs: the line of
/// `AppDelegate.swift` and the keys of `Info.plist`, in the iOS app of the
/// package or of the folder above it, when the package has background
/// jobs.
///
/// ```dart
/// final changed = IosBackgroundSetup(Directory.current).run(); // ['ios/Runner/Info.plist']
/// ```
final class IosBackgroundSetup {
  /// The line that registers the background tasks, with the plugins of the
  /// engine that runs them.
  static const String registration =
      '    FiberServicesPlugin.registerBackgroundJobs { engine in\n'
      '      GeneratedPluginRegistrant.register(with: engine)\n'
      '    }\n';

  /// The background modes the wakes need.
  static const List<String> modes = ['fetch', 'processing'];

  /// The identifiers of the background tasks, which Xcode completes with
  /// the bundle identifier of the app.
  static const List<String> identifiers = [
    r'$(PRODUCT_BUNDLE_IDENTIFIER).fiber.jobs.refresh',
    r'$(PRODUCT_BUNDLE_IDENTIFIER).fiber.jobs.processing',
  ];

  /// The root of the package.
  final Directory directory;

  /// The setup of the iOS app of the package in [directory].
  const IosBackgroundSetup(this.directory);

  /// Adds what is missing, and returns the files it changed, relative to
  /// [directory]. Nothing changes without a background job or an iOS app.
  List<String> run() {
    if (!_hasBackgroundJobs()) return const [];
    final runner = _runner();
    if (runner == null) return const [];
    final changed = <String>[];
    final delegate = File(p.join(runner.path, 'AppDelegate.swift'));
    if (delegate.existsSync()) {
      final updated = withRegistration(delegate.readAsStringSync());
      if (updated != null) {
        delegate.writeAsStringSync(updated);
        changed.add(p.relative(delegate.path, from: directory.path));
      }
    }
    final info = File(p.join(runner.path, 'Info.plist'));
    if (info.existsSync()) {
      final updated = withBackgroundKeys(info.readAsStringSync());
      if (updated != null) {
        info.writeAsStringSync(updated);
        changed.add(p.relative(info.path, from: directory.path));
      }
    }
    return changed;
  }

  /// [source] of an `AppDelegate.swift` that registers the background
  /// tasks, or `null` when it already does or has no place for the line.
  static String? withRegistration(String source) {
    if (source.contains('registerBackgroundJobs')) return null;
    final launch = RegExp(
      r'^(\s*)return super\.application\(\s*application,\s*didFinishLaunchingWithOptions',
      multiLine: true,
    ).firstMatch(source);
    if (launch == null) return null;
    var updated = source.replaceRange(launch.start, launch.start, registration);
    if (!RegExp(r'^import fiber_services$', multiLine: true).hasMatch(updated)) {
      final flutter = RegExp(r'^import Flutter\n', multiLine: true).firstMatch(updated);
      final at = flutter?.end ?? 0;
      updated = updated.replaceRange(at, at, 'import fiber_services\n');
    }
    return updated;
  }

  /// [source] of an `Info.plist` with the background modes and the task
  /// identifiers, or `null` when it already has them or is not a
  /// dictionary.
  static String? withBackgroundKeys(String source) {
    var updated = source;
    updated = _withStrings(source: updated, key: 'UIBackgroundModes', values: modes) ?? updated;
    updated = _withStrings(source: updated, key: 'BGTaskSchedulerPermittedIdentifiers', values: identifiers) ?? updated;
    return updated == source ? null : updated;
  }

  static String? _withStrings({required String source, required String key, required List<String> values}) {
    final array = RegExp('<key>$key</key>\\s*<array>([\\s\\S]*?)</array>').firstMatch(source);
    if (array != null) {
      final missing = [
        for (final value in values)
          if (!array.group(1)!.contains('<string>$value</string>')) value,
      ];
      if (missing.isEmpty) return null;
      final end = source.lastIndexOf('\n', array.end - '</array>'.length) + 1;
      return source.replaceRange(end, end, missing.map((value) => '\t\t<string>$value</string>\n').toList().join());
    }
    final close = source.lastIndexOf('</dict>');
    if (close < 0) return null;
    final entry = StringBuffer('\t<key>$key</key>\n\t<array>\n');
    for (final value in values) {
      entry.write('\t\t<string>$value</string>\n');
    }
    entry.write('\t</array>\n');
    return source.replaceRange(close, close, entry.toString());
  }

  bool _hasBackgroundJobs() {
    final lib = Directory(p.join(directory.path, 'lib'));
    if (!lib.existsSync()) return false;
    final background = RegExp(r'@Job\([^)]*isBackground:\s*true');
    for (final entity in lib.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart') && !entity.path.endsWith('.g.dart')) {
        if (background.hasMatch(entity.readAsStringSync())) return true;
      }
    }
    return false;
  }

  Directory? _runner() {
    for (final root in [directory.path, p.dirname(directory.absolute.path)]) {
      final runner = Directory(p.join(root, 'ios', 'Runner'));
      if (File(p.join(runner.path, 'AppDelegate.swift')).existsSync()) return runner;
    }
    return null;
  }
}
