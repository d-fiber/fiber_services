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

import 'package:fiber_services/src/tooling/generators/services/models/initializer_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';

/// The library of the service, imported by the generated file next to it.
const String _services = 'initialize_services.dart';

/// The library of the `@Initialize` functions, which stands for
/// `lib/init.dart`.
const String _init = 'init.dart';

/// The service of `initialize_services.dart`, as the first pass of the
/// builder would read it.
List<ServiceSpec> initializeServiceSpecs() => [
  const ServiceSpec(
    className: 'ReadyService',
    libraryUri: _services,
    typeName: 'ReadyService',
    typeLibraryUri: _services,
    references: [TypeReference(name: 'ReadyService', libraryUri: _services)],
    name: 'ready',
    folders: [],
    isLazy: false,
    dependencies: [],
    isInitializeDeclared: true,
  ),
];

/// The `@Initialize` functions of `init.dart`, in the order of the file.
List<InitializerSpec> initializeSpecs() => const [
  InitializerSpec(name: 'recordFirst', libraryUri: _init, isAsync: false),
  InitializerSpec(name: 'countLaunch', libraryUri: _init, isAsync: true),
  InitializerSpec(name: 'recordLast', libraryUri: _init, isAsync: false),
];
