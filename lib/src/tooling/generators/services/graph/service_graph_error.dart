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

import 'package:fiber_services/src/tooling/generators/services/models/dependency_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:source_gen/source_gen.dart';

/// A mistake in how the services need one another, which stops the build
/// with a message that says what to change.
///
/// Each one is found once every service is read, so it names classes
/// rather than pointing at one of them.
sealed class ServiceGraphError extends InvalidGenerationSourceError {
  /// The error that stops the build with [message].
  ServiceGraphError(super.message);
}

/// Two services are read as the same type, so a parameter of that type
/// could receive either.
final class SharedServiceTypeError extends ServiceGraphError {
  /// The error of [service], read as the type [other] is already read as.
  SharedServiceTypeError({required ServiceSpec service, required ServiceSpec other})
    : super(
        '${service.className} and ${other.className} are both registered '
        'as ${service.typeName}: make one of them implement another '
        'abstract class.',
      );
}

/// A required parameter of a service matches no service.
final class MissingDependencyError extends ServiceGraphError {
  /// The error of the required [parameter] of [service], which names
  /// [namesake], a service read as a type of the same name declared in
  /// another library, when there is one.
  MissingDependencyError({
    required ServiceSpec service,
    required DependencySpec parameter,
    required ServiceSpec? namesake,
  }) : super(
         '${service.className} needs a ${parameter.typeName} '
         '(${parameter.name}), ${_reason(parameter: parameter, namesake: namesake)}: annotate the '
         'class that provides it, or move the value into a private constant of its file.',
       );

  /// Why no service fills [parameter].
  static String _reason({required DependencySpec parameter, required ServiceSpec? namesake}) => namesake == null
      ? 'which no @Service gives'
      : 'declared in ${parameter.typeLibraryUri}, while the @Service '
            '${namesake.className} gives the ${namesake.typeName} of '
            '${namesake.typeLibraryUri}';
}

/// An internal service is lazy and no service needs it: it has no getter
/// either, so nothing would ever create it.
final class UnreachableInternalServiceError extends ServiceGraphError {
  /// The error of the internal lazy [service].
  UnreachableInternalServiceError(ServiceSpec service)
    : super(
        '${service.className} is internal and lazy, and no service needs '
        'it, so nothing would ever create it: give it to the constructor '
        'of a service, or remove internal or lazy.',
      );
}

/// Services need one another, so none of them can be created first.
final class DependencyCycleError extends ServiceGraphError {
  /// The error of [cycle], which starts and ends with the same service.
  DependencyCycleError(List<ServiceSpec> cycle)
    : super(
        'These services need each other, so none can be created first: '
        '${cycle.map((service) => service.className).join(' needs ')}.',
      );
}

/// A service has a smaller order than a service it needs, which the order
/// would create after it.
final class StartOrderConflictError extends ServiceGraphError {
  /// The error of [service], which needs [needed] of a larger order.
  StartOrderConflictError({required ServiceSpec service, required ServiceSpec needed})
    : super(
        '${service.className} (order: ${service.startOrder}) needs '
        '${needed.className} (order: ${needed.startOrder}), so a larger '
        'order cannot create ${needed.className} after it: give '
        '${needed.className} an order of ${service.startOrder} or less, '
        'or ${service.className} one of ${needed.startOrder} or more.',
      );
}
