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

import 'package:fiber_services/src/tooling/services/dart_names.dart';
import 'package:fiber_services/src/tooling/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/services/writing/generated_name_error.dart';
import 'package:fiber_services/src/tooling/services/writing/service_slots.dart';

/// One folder of services, written as the getters of one generated class:
/// `Services` for the root, `AppServices` for `app/`, `AppSyncServices` for
/// `app/sync/`.
///
/// Its services become getters, and its sub-folders getters of their own
/// classes, so that `Services.app.sync.request` follows the folders. The
/// root reads its slots directly through static getters; a folder class
/// reads them through `Services`.
sealed class FacadeGroup {
  /// The members every Dart class has, which a service or a folder cannot
  /// take.
  static const Set<String> _classMembers = {
    'hashCode',
    'runtimeType',
    'toString',
    'noSuchMethod',
  };

  /// The folders from the root to this one, empty for the root.
  final List<String> folders;

  /// The groups of the sub-folders, by folder name.
  final Map<String, FolderFacadeGroup> _children = {};

  /// The services whose file is directly in this folder.
  final List<ServiceSpec> _services = [];

  FacadeGroup._(this.folders);

  /// The name of the generated class.
  String get className;

  /// The names of the classes this group and the groups below declare.
  Iterable<String> get classNames => _groups.map((group) => group.className);

  /// The members of this class that are not a service nor a folder, by
  /// name, with what declares them.
  Map<String, String> get _ownMembers;

  /// This group, then every group below it.
  Iterable<FacadeGroup> get _groups sync* {
    yield this;
    for (final child in _children.values) {
      yield* child._groups;
    }
  }

  /// Puts [service] in the group of its folder, creating the groups on the
  /// way.
  void _add(ServiceSpec service) {
    var group = this;
    for (final folder in service.folders) {
      group = group._childOf(folder);
    }
    group._services.add(service);
  }

  /// The group of the sub-folder [folder], created when it has none yet.
  FolderFacadeGroup _childOf(String folder) => _children.putIfAbsent(
    folder,
    () => FolderFacadeGroup._([...folders, folder]),
  );

  /// Checks that every getter of this class, and of the classes below, has
  /// a name of its own that Dart accepts.
  ///
  /// Throws an [InvalidFolderNameError] when a folder cannot name a
  /// getter, and a [SharedMemberNameError] when two services, two folders,
  /// or a service and a folder would give the same getter, which would not
  /// compile.
  void check() {
    final members = <String, String>{
      for (final member in _classMembers) member: 'the generated code',
      ..._ownMembers,
    };
    void claim({required String member, required String owner}) {
      if (members[member] case final other?) {
        throw SharedMemberNameError(
          owner: owner,
          other: other,
          member: member,
          className: className,
        );
      }
      members[member] = owner;
    }

    for (final folder in _children.keys) {
      final getter = camelCase(folder);
      if (!isIdentifier(getter)) {
        throw InvalidFolderNameError(folder: folder, className: className);
      }
      _checkFolder(folder);
      claim(member: getter, owner: 'the folder "$folder"');
    }
    for (final service in _services) {
      claim(member: service.name, owner: service.className);
    }
    for (final child in _children.values) {
      child.check();
    }
  }

  /// The getters of this class: one per sub-folder, then one per service,
  /// each reading its field of [slots].
  String getters(ServiceSlots slots) {
    final buffer = StringBuffer();
    for (final MapEntry(key: folder, value: child) in _children.entries) {
      buffer
        ..writeln(
          '  /// The services in the folder `${child.folders.join('/')}`.',
        )
        ..writeln(_folderGetter(type: child.className, name: camelCase(folder)))
        ..writeln();
    }
    for (final service in _services) {
      buffer.write(_documentedGetter(service: service, slots: slots));
    }
    return buffer.toString();
  }

  /// The class of each sub-folder, each followed by the classes below it,
  /// each getter reading its field of [slots].
  String folderClasses(ServiceSlots slots) =>
      [for (final child in _children.values) child._class(slots)].join();

  /// Throws a [GeneratedNameError] when [folder], a sub-folder of this
  /// one, would give a name the generated code cannot take.
  void _checkFolder(String folder);

  /// The getter [name] of the class [type] of a sub-folder.
  String _folderGetter({required String type, required String name});

  /// The getter of [service], which reads the field [slot].
  String _serviceGetter({required ServiceSpec service, required String slot});

  /// The getter of [service], which reads its field of [slots], with its
  /// documentation.
  String _documentedGetter({
    required ServiceSpec service,
    required ServiceSlots slots,
  }) {
    final type = service.typeName;
    final when = service.isLazy
        ? 'created on the first read'
        : 'created by `Services.initialize()`';
    return (StringBuffer()
          ..writeln(
            service.className == type
                ? '  /// The [$type] of the app, $when.'
                : '  /// The [$type] of the app, a [${service.className}] $when.',
          )
          ..writeln('  ///')
          ..writeln(
            '  /// Throws a [ServicesNotInitializedError] when read before',
          )
          ..writeln('  /// `Services.initialize()`.')
          ..writeln(
            _serviceGetter(service: service, slot: slots.nameOf(service)),
          )
          ..writeln())
        .toString();
  }
}

/// The root folder, whose getters are the static getters of `Services`.
final class RootFacadeGroup extends FacadeGroup {
  /// The members of `Services` that are not a service or a folder, so that
  /// neither can take their names.
  static const Map<String, String> _servicesMembers = {
    'initialize': 'Services.initialize()',
    'dispose': 'Services.dispose()',
    'register': 'Services.register()',
  };

  /// The facades of [services], each one in the group of its folder.
  RootFacadeGroup(Iterable<ServiceSpec> services) : super._(const []) {
    services.forEach(_add);
  }

  @override
  String get className => 'Services';

  @override
  Map<String, String> get _ownMembers => _servicesMembers;

  /// Also throws a [SharedClassNameError] when two folders would name the
  /// same class, and a [FiberFolderError] when a first folder would name
  /// its class `FiberServices`, which the generated code already declares.
  @override
  void check() {
    _checkClassNames();
    super.check();
  }

  /// Throws a [SharedClassNameError] when two folders give the same class,
  /// such as `app_sync/` and `app/sync/`, both `AppSyncServices`.
  void _checkClassNames() {
    final folders = <String, String>{};
    for (final group in _groups) {
      final path = group.folders.join('/');
      if (folders[group.className] case final other?) {
        throw SharedClassNameError(
          other: other,
          path: path,
          className: group.className,
        );
      }
      folders[group.className] = path;
    }
  }

  @override
  void _checkFolder(String folder) {
    if (pascalCase(folder) == 'Fiber') {
      throw FiberFolderError(folder);
    }
  }

  @override
  String _folderGetter({required String type, required String name}) =>
      '  static const $type $name = $type._();';

  @override
  String _serviceGetter({required ServiceSpec service, required String slot}) =>
      '  static ${service.typeName} get ${service.name} => $slot.service;';
}

/// A folder below the root, written as a class of its own that `Services`
/// or the class of its parent folder hands out.
final class FolderFacadeGroup extends FacadeGroup {
  FolderFacadeGroup._(super.folders) : super._();

  @override
  String get className => '${folders.map(pascalCase).join()}Services';

  @override
  Map<String, String> get _ownMembers => const {};

  /// This class, then the classes of the sub-folders, each getter reading
  /// its field of [slots].
  String _class(ServiceSlots slots) =>
      '''
/// The services in the folder `${folders.join('/')}`.
final class $className {
  const $className._();

${getters(slots)}}

${folderClasses(slots)}''';

  @override
  void _checkFolder(String folder) {}

  @override
  String _folderGetter({required String type, required String name}) =>
      '  $type get $name => const $type._();';

  @override
  String _serviceGetter({required ServiceSpec service, required String slot}) =>
      '  ${service.typeName} get ${service.name} => Services.$slot.service;';
}
