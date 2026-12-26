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

import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';

/// The names of the private fields of `Services` that hold the services,
/// one `ServiceSlot` each.
///
/// Each service takes its [ServiceSpec.slotName], with a number added when
/// another service, or a private member of `Services`, already took it:
/// a root service named `appSyncRequest` and `Services.app.sync.request`
/// get `_appSyncRequest` and `_appSyncRequest2`.
final class ServiceSlots {
  /// The private members of `Services` that are not a slot, which no slot
  /// can take.
  static const Set<String> _ownFields = {'_scope', '_create'};

  /// The name of the slot of each service.
  final Map<ServiceSpec, String> _names;

  /// The slots of [creationOrder], the first created service keeping its
  /// name when two would share it.
  factory ServiceSlots(List<ServiceSpec> creationOrder) {
    final taken = {..._ownFields};
    final names = <ServiceSpec, String>{};
    for (final service in creationOrder) {
      var name = service.slotName;
      for (var suffix = 2; !taken.add(name); suffix++) {
        name = '${service.slotName}$suffix';
      }
      names[service] = name;
    }
    return ServiceSlots._(names);
  }

  const ServiceSlots._(this._names);

  /// The name of the field that holds [service], such as `_deviceNetwork`.
  ///
  /// Every service of the graph has one; a service outside it would keep
  /// its own [ServiceSpec.slotName].
  String nameOf(ServiceSpec service) => _names[service] ?? service.slotName;

  /// The local variable that holds [service] while its stage starts, such
  /// as `$deviceNetwork`: its slot without the `_`.
  String localOf(ServiceSpec service) => '\$${nameOf(service).substring(1)}';
}
