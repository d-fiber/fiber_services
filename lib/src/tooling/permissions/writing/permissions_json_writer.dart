import 'dart:convert';

import 'package:fiber_services/src/tooling/permissions/models/native_needs.dart';
import 'package:fiber_services/src/tooling/permissions/models/permission_use.dart';

/// `lib/gen/permissions.json` of [package] for [uses], every use of
/// `permissions` in its services: one entry per permission, sorted by
/// kind, with its variants, its uses and what the native files need.
///
/// `fiber build` reads it to write `Info.plist`, `AndroidManifest.xml` and
/// the entitlements of the app.
String writePermissionsJson({required String package, required List<PermissionUse> uses}) {
  final kinds = permissionKindsOf(uses);
  final permissions = [
    for (final kind in kinds)
      _permissionOf(
        kind: kind,
        uses: [
          for (final use in uses)
            if (use.kind == kind) use,
        ],
      ),
  ];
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
    'uses': [
      for (final use in sorted) {'service': use.owner, 'file': use.file, 'line': use.line, 'variants': use.variants},
    ],
    'android': needs.android,
    'apple': needs.apple,
    'entitlements': needs.entitlements,
  };
}
