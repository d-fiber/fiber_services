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

import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/service/errors/service_setup_error.dart';
import 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
import 'package:fiber_services/src/service/service_impl.dart';
import 'package:meta/meta.dart';

/// The place of one service in a `ServiceScope`: empty, holding what
/// creates it on its first read, or holding it.
@internal
final class ServiceSlot<T extends Object> {
  /// The service, `null` until it is set or created.
  T? _service;

  /// What creates the service on its first read, `null` once it is created
  /// or when the service is not lazy.
  ServiceCreate<T>? _create;

  /// The service as its class, `null` for a fake of a test, whose
  /// `isInitialized` turns `false` again once the slot is emptied.
  ServiceImpl? _implementation;

  /// Whether [_create] is running, so that a read during it is a cycle.
  bool _isCreating = false;

  /// An empty slot.
  ///
  /// Only `ServiceScope.slot` creates one.
  ServiceSlot();

  /// The service, created now when it is lazy and never read.
  ///
  /// Throws a [NotInitializedError] when the slot is empty, which
  /// means `Services.initialize()` has not run, and a [ServiceCycleError]
  /// when creating a lazy service reads it again through the services it
  /// needs.
  @pragma('vm:prefer-inline')
  @pragma('dart2js:prefer-inline')
  T get service => _service ?? _createService();

  /// Whether the slot holds a service, or what creates it.
  bool get isFilled => _service != null || _create != null;

  /// Fills the slot with [service].
  ///
  /// Throws a [ServiceAlreadyRegisteredError] when the slot is already
  /// filled.
  void set(T service) {
    checkEmpty();
    _service = service;
  }

  /// Fills the slot with [service] now, [implementation] being the class
  /// of a service with no `initialize()` of its own: its `isInitialized`
  /// turns `true` at once after.
  ///
  /// [service] is [implementation], or the class that times its calls.
  /// Throws a [ServiceAlreadyRegisteredError] when the slot is already
  /// filled.
  void fill({required T service, required ServiceImpl implementation}) {
    set(service);
    _implementation = implementation;
    unawaited(initializeService(implementation));
  }

  /// Runs the `initialize()` of [implementation] once, through [timing]
  /// when it is timed, then fills the slot with [service], so that the slot
  /// is only read once the service is ready.
  ///
  /// When `initialize()` throws, the slot stays empty. Throws a
  /// [ServiceAlreadyRegisteredError] when the slot was filled meanwhile.
  Future<void> start({required T service, required ServiceImpl implementation, ServiceTiming? timing}) async {
    await (timing == null ? initializeService(implementation) : timing(() => initializeService(implementation)));
    set(service);
    _implementation = implementation;
  }

  /// Fills the slot with [create], which builds the class of the service
  /// the first time it is read, then [wrap], which turns it into the class
  /// that times its calls when the service is timed.
  ///
  /// Throws a [ServiceAlreadyRegisteredError] when the slot is already
  /// filled.
  void setLazy<I extends ServiceImpl>({required I Function() create, T Function(I implementation)? wrap}) {
    checkEmpty();
    _create = () {
      final implementation = create();
      _implementation = implementation;
      unawaited(initializeService(implementation));
      return wrap == null ? implementation as T : wrap(implementation);
    };
  }

  /// Forgets the service and what creates it: nothing is called on the
  /// service, whose `isInitialized` turns `false` again.
  void empty() {
    final implementation = _implementation;
    _service = null;
    _create = null;
    _implementation = null;
    if (implementation != null) {
      unawaited(disposeService(implementation));
    }
  }

  /// Throws a [ServiceAlreadyRegisteredError] when the slot is already
  /// filled: a second service would silently hide the first.
  void checkEmpty() {
    if (isFilled) {
      throw ServiceAlreadyRegisteredError(T);
    }
  }

  /// Creates the lazy service, or throws when there is nothing to create.
  T _createService() {
    final create = _create;
    if (create == null) {
      throw NotInitializedError(
        name: '$T',
        remedy: 'await FiberServices.initialize() in main before runApp, or Services.initialize() in a test, first',
      );
    }
    if (_isCreating) {
      throw ServiceCycleError(T);
    }
    _isCreating = true;
    try {
      final service = create();
      _create = null;
      return _service = service;
    } finally {
      _isCreating = false;
    }
  }
}
