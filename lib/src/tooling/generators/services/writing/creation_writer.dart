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
import 'package:fiber_services/src/tooling/generators/services/graph/service_graph.dart';
import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/generated_imports.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/service_slots.dart';

/// Writes the body of `Services._create()`, which creates the services of
/// a [ServiceGraph] and fills their slots.
///
/// The `@Initialize` functions come first, one after the other and each
/// timed by `Chrono`, so that the services are created once they all ran.
/// Each timed service is created inside its traced class, and its
/// `initialize()` timed. The lazy services follow,
/// as what creates them on their first read, then each stage of the graph,
/// each service reading the services it needs from their slots.
final class CreationWriter {
  /// The services to create.
  final ServiceGraph _graph;

  /// The fields that hold the services.
  final ServiceSlots _slots;

  /// The `@Initialize` functions, in the order of their file.
  final List<InitializerSpec> _initializers;

  /// The writer of the services of a graph, held in their slots, created
  /// once the `@Initialize` functions ran.
  const CreationWriter({required this._graph, required this._slots, required this._initializers});

  /// The statements of `Services._create()`.
  String get body {
    final buffer = StringBuffer();
    for (final initializer in _initializers) {
      final member = "const ChronoMember(service: 'Initialize', method: '${initializer.name}')";
      final call = '$initializersPrefix.${initializer.name}';
      buffer.writeln(
        initializer.isAsync
            ? '    await Chrono.instance.timeFuture<void>(member: $member, call: () async => $call());'
            : '    Chrono.instance.timeCall<void>(member: $member, call: $call);',
      );
    }
    for (final service in _graph.creationOrder) {
      if (service.isLazy) {
        buffer.write(_lazy(service));
      }
    }
    for (final stage in _graph.stages) {
      buffer.write(_stage(stage));
    }
    return buffer.toString();
  }

  /// One stage: creates its services, fills the slots of the ones with
  /// nothing to await, then starts the others together, each slot filled
  /// once its `initialize()` completed, so that the next stage reads them
  /// ready and a failed start forgets the ones that did start.
  String _stage(List<ServiceSpec> stage) {
    final buffer = StringBuffer();
    for (final service in stage) {
      buffer.writeln('    final ${_slots.localOf(service)} = ${_creation(service)};');
    }
    final starts = <String>[];
    for (final service in stage) {
      final slot = _slots.nameOf(service);
      final local = _slots.localOf(service);
      final wrapped = _traced(service: service, created: local);
      if (!service.isInitializeDeclared) {
        buffer.writeln('    $slot.fill(service: $wrapped, implementation: $local);');
      } else if (service.tracedClassName == null) {
        starts.add('$slot.start(service: $local, implementation: $local)');
      } else {
        final member = "const ChronoMember(service: '${service.typeName}', method: 'initialize')";
        starts.add(
          '$slot.start(service: $wrapped, implementation: $local, '
          'timing: (initialize) => Chrono.instance.timeFuture<void>(member: $member, call: initialize))',
        );
      }
    }
    switch (starts) {
      case []:
        break;
      case [final start]:
        buffer.writeln('    await $start;');
      default:
        buffer.writeln('    await Future.wait([${starts.join(', ')}]);');
    }
    return buffer.toString();
  }

  /// What fills the slot of the lazy [service] with what creates it on its
  /// first read.
  String _lazy(ServiceSpec service) => switch (service.tracedClassName) {
    final traced? => '    ${_slots.nameOf(service)}.setLazy(create: () => ${_creation(service)}, wrap: $traced.new);\n',
    null => '    ${_slots.nameOf(service)}.setLazy(create: () => ${_creation(service)});\n',
  };

  /// [created], the expression of [service], in the class that times its
  /// calls when it has one.
  static String _traced({required ServiceSpec service, required String created}) => switch (service.tracedClassName) {
    final traced? => '$traced($created)',
    null => created,
  };

  /// The expression that creates [service], each service it needs read
  /// from its slot.
  String _creation(ServiceSpec service) {
    final arguments = [
      for (final dependency in _graph.dependencies[service] ?? const <ResolvedDependency>[]) _argument(dependency),
    ];
    return '${service.className}(${arguments.join(', ')})';
  }

  /// The service [dependency] receives, read from its slot and passed by
  /// its name or at its position.
  String _argument(ResolvedDependency dependency) {
    final value = '${_slots.nameOf(dependency.service)}.service';
    final parameter = dependency.parameter;
    return parameter.isNamed ? '${parameter.name}: $value' : value;
  }
}
