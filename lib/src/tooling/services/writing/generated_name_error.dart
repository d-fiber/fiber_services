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

import 'package:fiber_services/src/tooling/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/services/models/type_reference.dart';
import 'package:source_gen/source_gen.dart';

/// Two things would take the same name in the generated file, or a name
/// Dart refuses, which stops the build with the renaming to make.
sealed class GeneratedNameError extends InvalidGenerationSourceError {
  /// The error that stops the build with [message].
  GeneratedNameError(super.message);
}

/// A folder cannot name a getter: it does not start with a letter, or it
/// is a reserved word of Dart.
final class InvalidFolderNameError extends GeneratedNameError {
  /// The error of [folder], which would name a member of [className].
  InvalidFolderNameError({required String folder, required String className})
    : super(
        'The folder "$folder" cannot name a member of $className: name '
        'it with ASCII letters, digits and _, starting with a letter, and '
        'not with a reserved word of Dart such as class or new.',
      );
}

/// A first folder would name its class `FiberServices`, which the
/// generated code already declares.
final class FiberFolderError extends GeneratedNameError {
  /// The error of the first folder [folder].
  FiberFolderError(String folder)
    : super(
        'The folder "$folder" would name its class FiberServices, which '
        'the generated code already declares: rename the folder.',
      );
}

/// Two members of one generated class would share a name: two services,
/// two folders, a service and a folder, or one of them and a member every
/// class has.
final class SharedMemberNameError extends GeneratedNameError {
  /// The error of [owner] and [other], which would both be [member] in
  /// [className].
  SharedMemberNameError({
    required String owner,
    required String other,
    required String member,
    required String className,
  }) : super(
         '$owner and $other share the name "$member" in $className: '
         'rename one of them (@Service(name: ...) for a service).',
       );
}

/// Two folders would name the same class, such as `app_sync/` and
/// `app/sync/`, both `AppSyncServices`.
final class SharedClassNameError extends GeneratedNameError {
  /// The error of the folders [path] and [other], which would both name
  /// [className].
  SharedClassNameError({required String other, required String path, required String className})
    : super(
        'The folders "$other" and "$path" would both name the class '
        '$className: rename one of them.',
      );
}

/// A type of a service has the name of another type the generated file
/// writes, so it could not tell them apart.
final class SharedTypeNameError extends GeneratedNameError {
  /// The error of [service], which needs [reference] where its name
  /// already names the type of [owner].
  SharedTypeNameError({required ServiceSpec service, required TypeReference reference, required String owner})
    : super(
        '${service.className} needs the type ${reference.name} of '
        '${reference.libraryUri} in the generated file, where '
        '${reference.name} already names the one of $owner: rename one of '
        'them.',
      );
}

/// The registry of the jobs has the name of another type the generated
/// file writes.
final class SharedJobRegistryNameError extends GeneratedNameError {
  /// The error of the registry [jobs], whose name already names the type
  /// of [owner].
  SharedJobRegistryNameError({required TypeReference jobs, required String owner})
    : super(
        'The registry of the jobs, ${jobs.name}, is also the name of a type '
        'of $owner in the generated file: rename that type.',
      );
}

/// A type the fakes are written with has the name of another type of
/// `lib/gen/fakes.g.dart`, so the file could not tell them apart.
final class SharedFakeTypeNameError extends GeneratedNameError {
  /// The error of [fake], which needs [reference] where its name already
  /// names the type of [owner].
  SharedFakeTypeNameError({required String fake, required TypeReference reference, required String owner})
    : super(
        '$fake needs the type ${reference.name} of ${reference.libraryUri} in '
        'lib/gen/fakes.g.dart, where ${reference.name} already names the one '
        'of $owner: rename one of them.',
      );
}
