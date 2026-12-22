/// A use of `permissions` the build cannot read, which stops it: the build
/// must know every permission and option to write the native files.
final class PermissionUseError implements Exception {
  /// The file, from the package folder.
  final String file;

  /// The line, from 1.
  final int line;

  /// What is wrong and what to write instead.
  final String message;

  /// The error at [line] of [file].
  const PermissionUseError({required this.file, required this.line, required this.message});

  /// `permissions` kept or passed as a value.
  static const String keptMessage =
      '`permissions` must be read as `permissions.<permission>`, so that the build knows which permission the app '
      'uses.';

  /// An option of `request` that is not a constant.
  static const String optionMessage =
      'The options of `request` must be constants. Write two calls, one per case, inside an `if`.';

  /// A `request` with options on a part that is not `permissions.<x>`.
  static const String partMessage = 'Call `request` with options on `permissions.<permission>` itself.';

  @override
  String toString() => '$file:$line: $message';
}
