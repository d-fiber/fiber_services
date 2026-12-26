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

import 'dart:convert';

import 'package:fiber_services/src/tooling/generators/permissions/models/native_needs.dart';
import 'package:fiber_services/src/tooling/generators/permissions/models/permission_use.dart';

/// `lib/gen/permissions.json` of [package] for [uses], every use of
/// `permissions` in its services: one entry per permission, sorted by
/// kind, with its variants, its uses and what the native files need.
///
/// `fiber build` reads it to write `Info.plist`, `AndroidManifest.xml` and
/// the entitlements of the app.
String writePermissionsJson({required String package, required List<PermissionUse> uses}) {
  final kinds = permissionKindsOf(uses);
  final permissions = kinds
      .map(
        (kind) => _permissionOf(
          kind: kind,
          uses: [
            for (final use in uses)
              if (use.kind == kind) use,
          ],
        ),
      )
      .toList();
  return '${const JsonEncoder.withIndent('  ').convert({'package': package, 'permissions': permissions})}\n';
}

/// The kinds of `lib/gen/permissions.json`, in its order, which
/// `FiberServices.initialize` reads at the start.
List<String> permissionKindsOf(List<PermissionUse> uses) {
  final kinds = <String>[];
  for (final use in uses) {
    if (!kinds.contains(use.kind)) kinds.add(use.kind);
  }
  return kinds..sort();
}

Map<String, Object?> _permissionOf({required String kind, required List<PermissionUse> uses}) {
  final variants = <String>[];
  for (final use in uses) {
    for (final variant in use.variants) {
      if (!variants.contains(variant)) variants.add(variant);
    }
  }
  variants.sort();
  final needs = NativeNeeds.of(kind: kind, variants: variants);
  final sorted = [...uses]
    ..sort((first, second) => first.file == second.file ? first.line - second.line : first.file.compareTo(second.file));
  return {
    'kind': kind,
    'variants': variants,
    'uses': sorted
        .map((use) => {'service': use.owner, 'file': use.file, 'line': use.line, 'variants': use.variants})
        .toList(),
    'android': needs.android,
    'apple': needs.apple,
    'entitlements': needs.entitlements,
  };
}
