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

/// For generated code: what `lib/gen/services.g.dart` calls to create the
/// services, start them and run the background jobs.
///
/// An app or a service never imports it: `dart run fiber_services:build`
/// writes the files that do.
///
/// ```dart
/// import 'package:fiber_services/generated.dart' show ServiceScope, ServiceSlot, ServicesStartup;
/// ```
library;

export 'package:fiber_services/src/permissions/models/permission_kind.dart' show PermissionKind;
export 'package:fiber_services/src/preferences/codecs/preference_object_codecs.dart' show registerPreferenceObjectCodec;
export 'package:fiber_services/src/service/scope/lifecycle_callbacks.dart';
export 'package:fiber_services/src/service/scope/service_scope.dart';
export 'package:fiber_services/src/service/scope/service_slot.dart';
export 'package:fiber_services/src/service/startup/background_startup.dart' show runBackgroundJobs;
export 'package:fiber_services/src/service/startup/services_startup.dart';
