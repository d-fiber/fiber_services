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

import 'package:flutter/services.dart';

/// The interface of a plugin, as a Flutter plugin declares one: the app
/// calls its [instance], which reaches the platform through a channel,
/// and a test replaces it.
abstract interface class PathPlugin {
  /// The plugin the tasks call.
  static PathPlugin instance = const ChannelPathPlugin();

  /// The folder of the temporary files.
  Future<String> temporaryDirectory();
}

/// The plugin as the platform answers it, through the messenger of the
/// isolate: `BackgroundIsolateBinaryMessenger` in a worker.
final class ChannelPathPlugin implements PathPlugin {
  static const MethodChannel _channel = MethodChannel('jobs_test/path');

  /// The plugin.
  const ChannelPathPlugin();

  @override
  Future<String> temporaryDirectory() async =>
      await _channel.invokeMethod<String>('temporaryDirectory') ?? '';
}

/// A plugin that answers without the platform, which `flutter test`
/// cannot reach from a worker isolate.
final class FakePathPlugin implements PathPlugin {
  /// What it answers.
  static const String folder = '/fake/tmp';

  /// The fake.
  const FakePathPlugin();

  @override
  Future<String> temporaryDirectory() async => folder;
}

/// Installs [FakePathPlugin] in a worker isolate, as `JobsOptions.workerSetup`.
void installFakePathPlugin() => PathPlugin.instance = const FakePathPlugin();
