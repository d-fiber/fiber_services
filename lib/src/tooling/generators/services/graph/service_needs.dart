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

import 'package:fiber_services/src/tooling/generators/services/graph/resolved_dependency.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';

/// The services `Services.initialize()` creates that one service needs, so
/// that it is placed after all of them.
///
/// A lazy service is created when it is first read, by the service that
/// needs it, so what a lazy service needs counts as needed by its reader.
final class ServiceNeeds {
  /// The service that needs them.
  final ServiceSpec service;

  /// The services it needs that `Services.initialize()` creates, directly
  /// or through lazy services, in the order they were found.
  final Set<ServiceSpec> created;

  /// What [service] needs, found by following [dependencies] through the
  /// lazy services.
  factory ServiceNeeds.of({
    required ServiceSpec service,
    required Map<ServiceSpec, List<ResolvedDependency>> dependencies,
  }) {
    final created = <ServiceSpec>{};
    final seen = <ServiceSpec>{};
    void visit(ServiceSpec current) {
      for (final dependency in dependencies[current] ?? const <ResolvedDependency>[]) {
        final needed = dependency.service;
        if (!seen.add(needed)) continue;
        if (needed.isLazy) {
          visit(needed);
        } else {
          created.add(needed);
        }
      }
    }

    visit(service);
    return ServiceNeeds._(service: service, created: created);
  }

  const ServiceNeeds._({required this.service, required this.created});
}
