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

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/events/hub/event_hub.dart';
import 'package:fiber_services/src/service/errors/service_setup_error.dart';
import 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
import 'package:fiber_services/src/service/scope/service_slot.dart';
import 'package:meta/meta.dart';

export 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
export 'package:fiber_services/src/service/scope/service_slot.dart';

/// The services of an app, one [ServiceSlot] each, for the code the
/// builder generates.
///
/// The generated `Services` holds one scope and takes a slot from it for
/// each service. A service lives as long as the app: the scope never calls
/// anything on it, and [reset] only forgets it, for a test.
///
/// This library also exports [ServiceSlot] and the callbacks of the
/// generated code, so that the generated code imports one file.
@internal
final class ServiceScope {
  /// Every slot taken from this scope.
  final List<ServiceSlot<Object>> _slots = [];

  /// The [initialize] still running, `null` when none is.
  Future<void>? _initializing;

  /// What [isInitialized] shows.
  final ObservableBoolean _isInitialized = ObservableBoolean();

  /// Whether [initialize] completed and [reset] was not called since, now
  /// and as it changes; a failed [initialize] and the services put by hand
  /// in their slots leave it `false`.
  late final Observable<bool> isInitialized = _isInitialized.observable();

  /// A new, empty slot for a [T].
  ServiceSlot<T> slot<T extends Object>() {
    final slot = ServiceSlot<T>();
    _slots.add(slot);
    return slot;
  }

  /// Runs [create], which fills the slots, once at a time.
  ///
  /// Calling it again while it runs completes with the first call.
  /// When [create] throws, every slot is emptied and the error is thrown,
  /// so that a later call starts again from empty slots.
  ///
  /// Throws a [ServiceAlreadyRegisteredError], before [create] runs, when
  /// a slot is already filled.
  Future<void> initialize(CreateServices create) async {
    if (_initializing case final running?) return running;
    for (final slot in _slots) {
      slot.checkEmpty();
    }
    return _initializing = _initialize(create);
  }

  /// Empties every slot, without calling anything on the services they
  /// held, and closes the listens of the events, so that a test starts
  /// again from empty slots.
  ///
  /// It waits for an [initialize] still running first. Every slot reads
  /// empty once it returns, until it is filled again.
  Future<void> reset() async {
    if (_initializing case final running?) {
      await running.then<void>((_) {}, onError: (Object _) {});
    }
    _forget();
    await EventHub.instance.reset();
  }

  /// Runs [create] with the events held, so that an event sent from an
  /// `initialize()` reaches the services that listen from theirs, and empties the
  /// slots when it throws.
  Future<void> _initialize(CreateServices create) async {
    try {
      EventHub.instance.hold();
      await create();
      EventHub.instance.release();
      _isInitialized.set(true);
    } on Object {
      _forget();
      await EventHub.instance.reset();
      rethrow;
    } finally {
      _initializing = null;
    }
  }

  /// Empties every slot.
  void _forget() {
    _isInitialized.set(false);
    for (final slot in _slots) {
      slot.empty();
    }
  }
}
