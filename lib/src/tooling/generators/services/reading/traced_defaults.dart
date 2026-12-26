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

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fiber_services/src/tooling/generators/services/reading/service_declaration_error.dart';

/// Throws a [TracedDefaultMismatchError] when a method of [service] gives
/// an optional parameter a default value that the same method of
/// [contract] does not give.
///
/// The traced class is written from [contract] and passes every argument
/// on, so a call through it takes the default of the contract: the two
/// have to be the same for the timing to change nothing.
void checkTracedDefaults({required ClassElement service, required InterfaceType contract}) {
  for (final type in [contract, ...contract.element.allSupertypes]) {
    if (type.isDartCoreObject) continue;
    for (final method in type.methods) {
      final name = method.name;
      if (method.isStatic || name == null) continue;
      final implementation = service.thisType.lookUpMethod(name, service.library);
      if (implementation == null) continue;
      for (final parameter in method.formalParameters) {
        if (parameter.isRequired) continue;
        final serviceParameter = implementation.formalParameters
            .where((candidate) => parameter.isNamed ? candidate.name == parameter.name : !candidate.isNamed)
            .elementAtOrNull(parameter.isNamed ? 0 : method.formalParameters.indexOf(parameter));
        if (serviceParameter == null) continue;
        final contractDefault = parameter.defaultValueCode;
        final serviceDefault = serviceParameter.defaultValueCode;
        if (contractDefault != serviceDefault) {
          throw TracedDefaultMismatchError(
            element: service,
            method: name,
            parameter: parameter.name ?? '',
            serviceDefault: serviceDefault,
            contractDefault: contractDefault,
          );
        }
      }
    }
  }
}
