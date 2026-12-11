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

import 'dart:async';

import 'package:fiber_services/fiber_services.dart';

/// What the services of the startup scenarios did, in order, and how the
/// next scenario wants them to behave.
// Every service of a scenario writes to the same journal, so its members are
// static.
// ignore: avoid_classes_with_only_static_members
abstract final class StartupJournal {
  /// Each `init:<name>` and `dispose:<name>`, in the order they ran.
  static final List<String> events = [];

  /// Whether the `init()` of [FlakyService] throws.
  static bool isFlakyInitFailing = false;

  /// Whether the constructor of [PlainService] throws.
  static bool isPlainConstructorFailing = false;

  /// Whether the `dispose()` of [BrokenDisposeService] throws.
  static bool isDisposeFailing = false;

  /// How long the `init()` of [SlowService] takes.
  static Duration slowDelay = Duration.zero;

  /// How many times each service was created.
  static final Map<String, int> created = {};

  /// Whether the jobs were started and paused when [FirstService] ran its
  /// `init()`, `null` before it ran it or without the jobs.
  static bool? isJobsPausedAtInit;

  /// Whether the jobs were still started when [FirstService] was released.
  static bool? isJobsStartedAtDispose;

  /// Forgets every event and gives every switch its default back.
  static void reset() {
    events.clear();
    created.clear();
    isJobsPausedAtInit = null;
    isJobsStartedAtDispose = null;
    isFlakyInitFailing = false;
    isPlainConstructorFailing = false;
    isDisposeFailing = false;
    slowDelay = Duration.zero;
  }

  static void _created(String name) => created.update(name, (count) => count + 1, ifAbsent: () => 1);
}

/// Thrown by the services told to fail.
final class StartupFailure implements Exception {
  /// The service that failed.
  final String service;

  /// The failure of [service].
  const StartupFailure(this.service);

  @override
  String toString() => 'StartupFailure: $service';
}

/// A service ordered before every other one.
final class FirstService extends ServiceImpl {
  /// Records its creation.
  FirstService() {
    StartupJournal._created('first');
  }

  @override
  Future<void> init() async {
    StartupJournal.events.add('init:first');
    if (Jobs.isInitialized.value) {
      StartupJournal.isJobsPausedAtInit = Jobs.isPaused;
    }
  }

  @override
  void dispose() {
    StartupJournal.events.add('dispose:first');
    StartupJournal.isJobsStartedAtDispose = Jobs.isInitialized.value;
  }
}

/// A service whose `init()` takes [StartupJournal.slowDelay].
final class SlowService extends ServiceImpl {
  /// Records its creation.
  SlowService() {
    StartupJournal._created('slow');
  }

  @override
  Future<void> init() async {
    await Future<void>.delayed(StartupJournal.slowDelay);
    StartupJournal.events.add('init:slow');
  }

  @override
  Future<void> dispose() async => StartupJournal.events.add('dispose:slow');
}

/// A service whose `init()` throws when [StartupJournal.isFlakyInitFailing].
final class FlakyService extends ServiceImpl {
  /// Records its creation.
  FlakyService() {
    StartupJournal._created('flaky');
  }

  @override
  Future<void> init() async {
    if (StartupJournal.isFlakyInitFailing) {
      throw const StartupFailure('flaky');
    }
    StartupJournal.events.add('init:flaky');
  }

  @override
  void dispose() => StartupJournal.events.add('dispose:flaky');
}

/// A service with nothing to await, whose constructor throws when
/// [StartupJournal.isPlainConstructorFailing].
final class PlainService extends ServiceImpl {
  /// Records its creation.
  PlainService() {
    if (StartupJournal.isPlainConstructorFailing) {
      throw const StartupFailure('plain');
    }
    StartupJournal._created('plain');
  }

  @override
  void dispose() => StartupJournal.events.add('dispose:plain');
}

/// A service only given to [DependentService].
final class HiddenService extends ServiceImpl {
  /// Records its creation.
  HiddenService() {
    StartupJournal._created('hidden');
  }

  @override
  void dispose() => StartupJournal.events.add('dispose:hidden');
}

/// A service that needs [SlowService], [FlakyService] and [HiddenService].
final class DependentService extends ServiceImpl {
  /// The slow service it needs.
  final SlowService slow;

  /// The flaky service it needs.
  final FlakyService flaky;

  /// The internal service it needs.
  final HiddenService hidden;

  /// Records its creation, with what it needs.
  DependentService({required this.slow, required this.flaky, required this.hidden}) {
    StartupJournal._created('dependent');
  }

  @override
  Future<void> init() async => StartupJournal.events.add('init:dependent');

  @override
  void dispose() => StartupJournal.events.add('dispose:dependent');
}

/// A service created on its first read.
final class LazyService extends ServiceImpl {
  /// The service it needs.
  final PlainService plain;

  /// Records its creation, with what it needs.
  LazyService(this.plain) {
    StartupJournal._created('lazy');
  }

  @override
  void dispose() => StartupJournal.events.add('dispose:lazy');
}

/// A service whose `dispose()` throws when [StartupJournal.isDisposeFailing].
final class BrokenDisposeService extends ServiceImpl {
  /// Records its creation.
  BrokenDisposeService() {
    StartupJournal._created('brokenDispose');
  }

  @override
  void dispose() {
    StartupJournal.events.add('dispose:brokenDispose');
    if (StartupJournal.isDisposeFailing) {
      throw const StartupFailure('brokenDispose');
    }
  }
}
