/// One use of `permissions.<kind>` in a services package, as the build
/// finds it and saves it in `.permission.json`.
final class PermissionUse {
  /// The kind, such as `camera`.
  final String kind;

  /// The class of the service that uses it, such as `ScanServiceImpl`.
  final String owner;

  /// The file, from the package folder.
  final String file;

  /// The line of the use, from 1.
  final int line;

  /// What the use needs beyond reading: `precise`, `approximate`,
  /// `always`, `full`, `writeOnly`, `scan`, `connect`, `advertise`; empty
  /// for a read.
  final List<String> variants;

  /// The use of [kind] by [owner] at [line] of [file], needing [variants].
  const PermissionUse({
    required this.kind,
    required this.owner,
    required this.file,
    required this.line,
    this.variants = const <String>[],
  });

  /// The use saved as [json].
  factory PermissionUse.fromJson(Map<String, Object?> json) => PermissionUse(
    kind: json['kind']! as String,
    owner: json['service']! as String,
    file: json['file']! as String,
    line: json['line']! as int,
    variants: [...(json['variants']! as List<Object?>).whereType<String>()],
  );

  /// The use as JSON, as `lib/gen/permissions.json` lists it.
  Map<String, Object?> toJson() => {'service': owner, 'file': file, 'line': line, 'variants': variants, 'kind': kind};
}
