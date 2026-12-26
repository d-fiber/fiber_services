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

import 'package:fiber_services/src/tooling/generators/services/graph/service_graph.dart';
import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/creation_writer.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/facade_group.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/service_slots.dart';

/// Writes the generated `Services`: one slot per service of a
/// [ServiceGraph], `initialize()`, which creates them, `reset()`,
/// `isInitialized` and `register()`, then the getters of the root folder.
final class ServicesClassWriter {
  /// The services to create.
  final ServiceGraph _graph;

  /// The fields that hold the services.
  final ServiceSlots _slots;

  /// The getters of the root folder.
  final RootFacadeGroup _facades;

  /// The `@Initialize` functions, called before any service is created.
  final List<InitializerSpec> _initializers;

  /// Whether the services declare `@Analytics` groups, which
  /// `Services.analytika` reaches.
  final bool _isReachingAnalytics;

  /// The writer of `Services` for the services of a graph, held in their
  /// slots and read through the getters of the root folder, created once
  /// the `@Initialize` functions ran.
  const ServicesClassWriter({
    required this._graph,
    required this._slots,
    required this._facades,
    required this._initializers,
    this._isReachingAnalytics = false,
  });

  /// The source of the class `Services`.
  String get source =>
      '''
/// Every service of the app, read through one getter each.
///
/// A service is reached by the folder of its file, so a service in
/// `lib/src/app/localization_service.dart` is read with
/// `Services.app.localization`. The services are ready to read once
/// `FiberServices.initialize()` completed.
abstract final class Services {
  static final ServiceScope _scope = ServiceScope();

$_slotFields
$_initializeDoc
  static Future<void> initialize() => _scope.initialize(_create);

  static Future<void> _create() async {
${CreationWriter(graph: _graph, slots: _slots, initializers: _initializers).body}  }

$_resetDoc
  @visibleForTesting
  static Future<void> reset() => _scope.reset();

$_isInitializedDoc
  static Observable<bool> get isInitialized => _scope.isInitialized;

${_isReachingAnalytics ? _analytikaField : ''}$_registerDoc
  static void register<T extends Object>({required T service}) {
$_registerCases    throw ServiceNotRegistrableError(T);
  }

${_facades.getters(_slots)}}

''';

  /// One field per service, holding its slot, in the order they are
  /// created.
  String get _slotFields => _graph.creationOrder.map(_slotField).toList().join();

  /// The field that holds the slot of [service].
  String _slotField(ServiceSpec service) =>
      '  static final ServiceSlot<${service.typeName}> '
      '${_slots.nameOf(service)} = _scope.slot();\n';

  /// The branches of `register()`, one per service, which put the fake in
  /// the slot of the type it is read as.
  String get _registerCases => _graph.creationOrder
      .map(
        (service) =>
            '''
    if (T == ${service.typeName}) {
      ${_slots.nameOf(service)}.set(service as ${service.typeName});
      return;
    }
''',
      )
      .toList()
      .join();
}

/// The documentation of the generated `Services.initialize()`.
const String _initializeDoc = '''
  /// Creates every service of the app, so that each getter is ready to read.
  ///
  /// The app does not call it: `FiberServices.initialize()` does, once the
  /// logs and the preferences are ready. A test that only
  /// needs the services calls it alone:
  ///
  /// ```dart
  /// await Services.initialize();
  /// addTearDown(Services.reset);
  ///
  /// Services.app.localization.language;
  /// ```
  ///
  /// A service is created after the services it needs, and its `initialize()`
  /// completes before anything reads it. A lazy service is created the first
  /// time its getter is read.
  ///
  /// When a service throws, from its constructor or its `initialize()`, the
  /// services already started are forgotten and the error is thrown, so a
  /// later call starts again from scratch. Calling it again while it runs
  /// completes with the first call.
  ///
  /// Throws a [ServiceAlreadyRegisteredError] when a service is already
  /// there, created by an earlier call or put by [register].''';

/// The documentation of the generated `Services.reset()`.
const String _resetDoc = '''
  /// Forgets every service and every fake of [register], so that the next
  /// test starts again from none.
  ///
  /// Nothing is called on the services: a service lives as long as the app,
  /// and a timer or a socket it opened stays open, so a test replaces such a
  /// service with a fake. The getters throw after it, until [initialize]
  /// runs again.''';

/// The documentation of the generated `Services.isInitialized`.
const String _isInitializedDoc = '''
  /// Whether the services are created and ready to read, now and as it
  /// changes.
  ///
  /// It is `false` before [initialize] completes, after a failed one, after
  /// [reset], and when only fakes of [register] are there.
  ///
  /// ```dart
  /// Services.isInitialized.value;               // false
  /// await Services.initialize();
  /// Services.isInitialized.value;               // true
  /// Services.isInitialized.stream.listen(show); // true, then false
  /// ```''';

/// The documentation of the generated `Services.register()`.
const String _registerDoc = '''
  /// Puts [service] in place of the service read as [T], so that a test
  /// reads a fake through the same getters as the app.
  ///
  /// ```dart
  /// Services.register<NetworkService>(service: FakeNetworkService());
  /// addTearDown(Services.reset);
  /// ```
  ///
  /// Throws a [ServiceNotRegistrableError] when no service is read as [T],
  /// and a [ServiceAlreadyRegisteredError] when the service read as [T] is
  /// already there.''';

/// The field of the generated `Services` that reaches the `@Analytics`
/// groups.
const String _analytikaField = '''
  /// The `@Analytics` groups of the services, for a test to read what a
  /// service sent:
  ///
  /// ```dart
  /// expect(Services.analytika.payment.succeeded.sent, [
  ///   const PaymentSucceededSent(amountCents: 1200),
  /// ]);
  /// ```
  @visibleForTesting
  static const ServicesAnalytika analytika = ServicesAnalytika._();

''';
