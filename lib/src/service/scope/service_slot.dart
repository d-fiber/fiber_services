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

import 'package:fiber_services/src/service/errors/service_setup_error.dart';
import 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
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

  /// Whether [_create] is running, so that a read during it is a cycle.
  bool _isCreating = false;

  /// An empty slot.
  ///
  /// Only `ServiceScope.slot` creates one.
  ServiceSlot();

  /// The service, created now when it is lazy and never read.
  ///
  /// Throws a [ServicesNotInitializedError] when the slot is empty, which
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

  /// Awaits [init], then fills the slot with [service], so that the slot is
  /// only read once the service is ready.
  ///
  /// When [init] throws, the slot stays empty. Throws a
  /// [ServiceAlreadyRegisteredError] when the slot was filled meanwhile.
  Future<void> start({required T service, required ServiceInit init}) async {
    await init();
    set(service);
  }

  /// Fills the slot with [create], which builds the service the first time
  /// it is read.
  ///
  /// Throws a [ServiceAlreadyRegisteredError] when the slot is already
  /// filled.
  void setLazy(ServiceCreate<T> create) {
    checkEmpty();
    _create = create;
  }

  /// Forgets the service and what creates it, without calling anything on
  /// the service.
  void empty() {
    _service = null;
    _create = null;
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
      throw ServicesNotInitializedError(T);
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
