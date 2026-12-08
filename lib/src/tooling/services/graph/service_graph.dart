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

import 'dart:collection';

import 'package:fiber_services/src/tooling/services/graph/resolved_dependency.dart';
import 'package:fiber_services/src/tooling/services/graph/service_graph_error.dart';
import 'package:fiber_services/src/tooling/services/graph/service_index.dart';
import 'package:fiber_services/src/tooling/services/graph/service_needs.dart';
import 'package:fiber_services/src/tooling/services/models/service_spec.dart';

/// The services of the app with their dependencies matched, in the order
/// they can be created.
final class ServiceGraph {
  /// The parameters of each service, matched to the services they receive.
  final Map<ServiceSpec, List<ResolvedDependency>> dependencies;

  /// Every service, each one after the services it needs, the smaller
  /// `@Service(order:)` first among those that do not need each other.
  final List<ServiceSpec> creationOrder;

  /// The services `Services.initialize()` creates, lazy ones aside, in
  /// stages: every service of a stage needs only services of the stages
  /// before it, so the `init()` of a stage run together.
  ///
  /// A stage never mixes two orders, so that every `init()` of a smaller
  /// order completes before any `init()` of a larger one starts.
  final List<List<ServiceSpec>> stages;

  /// The graph of [services].
  ///
  /// Throws a [ServiceGraphError] when two services share a type, a
  /// required parameter matches no service, an internal lazy service is
  /// needed by none, services need each other, or a service has a smaller
  /// order than a service it needs.
  factory ServiceGraph(List<ServiceSpec> services) {
    final index = ServiceIndex(services);
    final dependencies = <ServiceSpec, List<ResolvedDependency>>{
      for (final service in services) service: index.resolve(service),
    };
    _checkInternals(dependencies);
    final needs = [
      for (final service in _byDependencies(dependencies))
        ServiceNeeds.of(service: service, dependencies: dependencies),
    ];
    needs.forEach(_checkStartOrder);
    final creationOrder = _byStartOrder(needs);
    return ServiceGraph._(
      dependencies: dependencies,
      creationOrder: [for (final needs in creationOrder) needs.service],
      stages: _stagesOf(creationOrder),
    );
  }

  const ServiceGraph._({
    required this.dependencies,
    required this.creationOrder,
    required this.stages,
  });

  /// Throws an [UnreachableInternalServiceError] when an internal service
  /// is lazy and no service of [dependencies] needs it.
  static void _checkInternals(
    Map<ServiceSpec, List<ResolvedDependency>> dependencies,
  ) {
    final needed = <ServiceSpec>{
      for (final resolved in dependencies.values)
        for (final dependency in resolved) dependency.service,
    };
    for (final service in dependencies.keys) {
      if (service.isInternal && service.isLazy && !needed.contains(service)) {
        throw UnreachableInternalServiceError(service);
      }
    }
  }

  /// The services of [dependencies] in an order where each comes after the
  /// services it needs.
  ///
  /// Throws a [DependencyCycleError] when services need one another.
  static List<ServiceSpec> _byDependencies(
    Map<ServiceSpec, List<ResolvedDependency>> dependencies,
  ) {
    final ordered = <ServiceSpec>{};
    final visiting = <ServiceSpec>{};
    void visit(ServiceSpec service) {
      if (ordered.contains(service)) return;
      if (!visiting.add(service)) {
        final path = visiting.toList();
        throw DependencyCycleError([
          ...path.skip(path.indexOf(service)),
          service,
        ]);
      }
      for (final dependency
          in dependencies[service] ?? const <ResolvedDependency>[]) {
        visit(dependency.service);
      }
      visiting.remove(service);
      ordered.add(service);
    }

    dependencies.keys.forEach(visit);
    return ordered.toList();
  }

  /// Throws a [StartOrderConflictError] when the service of [needs] has a
  /// smaller order than a service it needs: the order would create it
  /// before what it needs.
  ///
  /// A lazy service is not checked, since `Services.initialize()` does not
  /// create it: the services that read it are.
  static void _checkStartOrder(ServiceNeeds needs) {
    final service = needs.service;
    if (service.isLazy) return;
    for (final needed in needs.created) {
      if (needed.startOrder > service.startOrder) {
        throw StartOrderConflictError(service: service, needed: needed);
      }
    }
  }

  /// [sorted] sorted by order, keeping the order of the dependencies within
  /// one order. [_checkStartOrder] made sure that a service never needs one
  /// of a larger order, so the dependencies still come first.
  static List<ServiceNeeds> _byStartOrder(List<ServiceNeeds> sorted) {
    final byOrder = SplayTreeMap<int, List<ServiceNeeds>>();
    for (final needs in sorted) {
      (byOrder[needs.service.startOrder] ??= []).add(needs);
    }
    return [for (final sameOrder in byOrder.values) ...sameOrder];
  }

  /// The services of [creationOrder] that are not lazy, cut into stages.
  ///
  /// A service goes one stage after the last stage of the services it
  /// needs that have its order, and a new order starts a new stage.
  static List<List<ServiceSpec>> _stagesOf(List<ServiceNeeds> creationOrder) {
    final stages = <List<ServiceSpec>>[];
    final stageOf = <ServiceSpec, int>{};
    var firstOfOrder = 0;
    int? startOrder;
    for (final ServiceNeeds(:service, :created) in creationOrder) {
      if (service.isLazy) continue;
      if (service.startOrder != startOrder) {
        startOrder = service.startOrder;
        firstOfOrder = stages.length;
      }
      var stage = firstOfOrder;
      for (final needed in created) {
        if (stageOf[needed] case final neededStage? when neededStage >= stage) {
          stage = neededStage + 1;
        }
      }
      while (stages.length <= stage) {
        stages.add([]);
      }
      stages[stage].add(service);
      stageOf[service] = stage;
    }
    return stages;
  }
}
