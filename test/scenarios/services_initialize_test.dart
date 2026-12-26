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

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/initialize/generate_initialize_services.dart';
import 'support/initialize/initialize_services.dart';
import 'support/initialize/initialize_services.g.dart';

Future<void> _startFiber({required PreferencesStorage preferences, DatabaseKeyStore? keys}) => FiberServices.initialize(
  log: const LogOptions(isPrintingToConsole: false),
  database: sqlite3.openInMemory(),
  keys: keys ?? MemoryKeyStore(),
  logDevice: const LogDeviceSource.none(),
  analytikaDevice: const AnalytikaDeviceSource.none(),
  preferences: preferences,
);

void main() {
  setUp(InitializeJournal.reset);
  tearDown(() async {
    InitializeJournal.reset();
    await FiberServices.reset();
  });

  test('the generated file of these scenarios is the one the builder writes now', () {
    // Arrange
    final file = File(initializeServicesPath);

    // Act
    final written = writeInitializeServices();

    // Assert
    expect(
      file.readAsStringSync(),
      written,
      reason: 'Run dart run test/scenarios/support/initialize/generate_initialize_services.dart',
    );
  });

  test('the functions run in the order of their file before the service is created', () async {
    // Arrange
    final events = InitializeJournal.events;

    // Act
    await _startFiber(preferences: MemoryPreferencesStorage());

    // Assert
    expect(events, ['recordFirst', 'countLaunch', 'recordLast', 'created:ready', 'init:ready']);
  });

  test('a function reads and writes the preferences, encrypted ones included', () async {
    // Arrange
    final storage = MemoryPreferencesStorage();
    final keys = MemoryKeyStore();
    await _startFiber(preferences: storage, keys: keys);
    await FiberServices.reset();
    InitializeJournal.reset();

    // Act
    await _startFiber(preferences: storage, keys: keys);

    // Assert
    expect(InitializeJournal.launchCount, 2);
    expect(InitializeJournal.token, 'token-2');
    expect(storage.values['init.token'], isNot(contains('token-2')));
  });

  test('a function that throws stops the start before any service, and a later start goes through', () async {
    // Arrange
    InitializeJournal.isLastFailing = true;

    // Act
    final start = _startFiber(preferences: MemoryPreferencesStorage());

    // Assert
    await expectLater(start, throwsA(isA<StateError>()));
    expect(InitializeJournal.events, ['recordFirst', 'countLaunch']);
    expect(FiberServices.isInitialized.value, isFalse);
    expect(Services.isInitialized.value, isFalse);
    InitializeJournal.reset();
    await _startFiber(preferences: MemoryPreferencesStorage());
    expect(InitializeJournal.events.last, 'init:ready');
    expect(FiberServices.isInitialized.value, isTrue);
  });
}
