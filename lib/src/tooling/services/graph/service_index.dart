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

import 'package:fiber_services/src/tooling/services/graph/resolved_dependency.dart';
import 'package:fiber_services/src/tooling/services/graph/service_graph_error.dart';
import 'package:fiber_services/src/tooling/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/services/models/type_key.dart';

/// The services of the app by the type they are read as, which matches
/// each parameter of a constructor to the service it receives.
final class ServiceIndex {
  /// Each service, by the key of the type it is read as.
  final Map<TypeKey, ServiceSpec> _byType;

  /// The index of [services].
  ///
  /// Throws a [SharedServiceTypeError] when two of them are read as the
  /// same type.
  factory ServiceIndex(List<ServiceSpec> services) {
    final byType = <TypeKey, ServiceSpec>{};
    for (final service in services) {
      if (byType[service.typeKey] case final other?) {
        throw SharedServiceTypeError(service: service, other: other);
      }
      byType[service.typeKey] = service;
    }
    return ServiceIndex._(byType);
  }

  const ServiceIndex._(this._byType);

  /// The parameters of [service] matched to the services they receive, by
  /// their type and the library that declares it.
  ///
  /// An optional parameter that no service fills is left out. A
  /// positional one also ends the positional arguments, since the next
  /// ones would land in its place.
  ///
  /// Throws a [MissingDependencyError] when a required parameter matches
  /// no service.
  List<ResolvedDependency> resolve(ServiceSpec service) {
    final resolved = <ResolvedDependency>[];
    var skipsPositional = false;
    for (final parameter in service.dependencies) {
      final match = _byType[parameter.typeKey];
      if (match == null && parameter.isRequired) {
        throw MissingDependencyError(
          service: service,
          parameter: parameter,
          namesake: _namesakeOf(parameter),
        );
      }
      if (!parameter.isNamed && (match == null || skipsPositional)) {
        skipsPositional = true;
        continue;
      }
      if (match != null) {
        resolved.add(ResolvedDependency(parameter: parameter, service: match));
      }
    }
    return resolved;
  }

  /// The service read as a type of the same name as the type of
  /// [parameter], declared in another library, `null` when there is none.
  ServiceSpec? _namesakeOf(DependencySpec parameter) => _byType.values
      .where((service) => service.typeName == parameter.typeName)
      .firstOrNull;
}
