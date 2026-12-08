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

import 'dart:io';

/// Regenerates the bridge of every part from its contract in
/// `pigeons/<group>/`.
///
/// The native code is grouped by feature: `daemon` reads the device, and a
/// new group sits next to it with the same shape, its contracts in
/// `pigeons/<group>/` and its native files in the `<group>` folder of each
/// platform. The script finds every group by itself: adding one only takes
/// its folder in `pigeons/`.
///
/// Run it from the package folder after changing or adding a contract. The
/// output follows the rules of the repository: no comment in the native
/// files, no record in the Dart files.
///
/// ```sh
/// dart run tool/generate_bridge.dart
/// ```
Future<void> main() async {
  for (final contract in _contracts()) {
    await _generateBridgeOf(contract);
    stdout.writeln('Generated the bridge of $contract');
  }
  await _runDart(['format', 'lib/gen/bridge']);
}

/// Every contract of `pigeons/`, sorted by group then by part
/// (`daemon/battery`, `daemon/clock_events`...).
List<Contract> _contracts() => <Contract>[
  for (final group in _groups())
    for (final part in _partsOf(group)) Contract(group: group, part: part),
];

/// The name of every folder of `pigeons/`, sorted (`daemon`...).
List<String> _groups() =>
    Directory('pigeons')
        .listSync()
        .whereType<Directory>()
        .map((folder) => folder.uri.pathSegments.reversed.skip(1).first)
        .toList()
      ..sort();

/// The name of every contract of `pigeons/[group]/`, sorted (`battery`,
/// `clock_events`...).
List<String> _partsOf(String group) =>
    Directory('pigeons/$group')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .map((file) => file.uri.pathSegments.last.replaceAll('.dart', ''))
        .toList()
      ..sort();

/// Runs Pigeon on [contract], then removes the comments of the native files
/// it wrote and the records of its Dart file.
Future<void> _generateBridgeOf(Contract contract) async {
  final pigeon = await _runDart(['run', 'pigeon', '--input', contract.input]);
  stdout.write(pigeon.stdout);
  for (final path in contract.nativeOutputs) {
    final file = File(path);
    if (file.existsSync()) {
      file.writeAsStringSync(
        withoutComments(
          source: file.readAsStringSync(),
          language: NativeLanguage.ofPath(path),
        ),
      );
    }
  }
  final dartFile = File(contract.dartOutput);
  dartFile.writeAsStringSync(withoutRecords(dartFile.readAsStringSync()));
}

/// The contract of one part of one group, in `pigeons/<group>/<part>.dart`.
///
/// The paths below follow the ones the contract configures, so that the
/// script finds the files Pigeon wrote.
///
/// ```dart
/// const contract = Contract(group: 'daemon', part: 'battery');
/// contract.dartOutput; // 'lib/gen/bridge/daemon/battery.g.dart'
/// ```
final class Contract {
  /// The group of the part, `daemon` for the device.
  final String group;

  /// The part, `battery` or `clock_events`.
  final String part;

  /// The contract of [part] in [group].
  const Contract({required this.group, required this.part});

  /// The file of the contract, the input of Pigeon.
  String get input => 'pigeons/$group/$part.dart';

  /// The Dart file Pigeon writes.
  String get dartOutput => 'lib/gen/bridge/$group/$part.g.dart';

  /// The native files Pigeon may write. A contract only writes the
  /// platforms of its family (no Kotlin for a desktop part, no C++ or
  /// GObject for a phone part), so a missing file is skipped.
  List<String> get nativeOutputs {
    final type = part
        .split('_')
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join();
    const swiftSources = 'darwin/fiber_services/Sources/fiber_services';
    return [
      'android/src/main/kotlin/dev/caleb/$group/bridge/$type.g.kt',
      '$swiftSources/$group/bridge/$type.g.swift',
      'windows/$group/bridge/$part.g.h',
      'windows/$group/bridge/$part.g.cpp',
      'linux/$group/bridge/$part.g.h',
      'linux/$group/bridge/$part.g.cc',
    ];
  }

  @override
  String toString() => '$group/$part';
}

/// Runs the `dart` command with [arguments], printing its errors, and
/// exits with its code when it fails.
Future<ProcessResult> _runDart(List<String> arguments) async {
  final result = await Process.run(Platform.resolvedExecutable, arguments);
  stderr.write(result.stderr);
  if (result.exitCode != 0) {
    exit(result.exitCode);
  }
  return result;
}

/// The list comparison Pigeon writes in every Dart bridge, which walks the
/// list with `indexed` and a `(int, dynamic)` record.
final RegExp _recordListComparison = RegExp(
  r'a\.indexed\s*\.every\(\s*\(\(int, dynamic\) item\)\s*=>\s*'
  r'_deepEquals\(item\.\$2, b\[item\.\$1\]\),?\s*\)',
);

/// The same comparison by index, without a record.
const String _indexListComparison =
    'Iterable<int>.generate(a.length)'
    '.every((int index) => _deepEquals(a[index], b[index]))';

/// [source], a Dart bridge written by Pigeon, with its list comparison
/// walking the indexes instead of `indexed` records.
///
/// The code of this repository uses no record, generated code included.
/// Throws a [RecordLeftException] when a record is still there afterwards,
/// which means a new version of Pigeon writes the comparison another way
/// and [_recordListComparison] has to follow it.
///
/// ```dart
/// withoutRecords('a.indexed.every(((int, dynamic) item) => '
///     '_deepEquals(item.\$2, b[item.\$1]))');
/// // 'Iterable<int>.generate(a.length).every((int index) => ...)'
/// ```
String withoutRecords(String source) {
  final rewritten = source.replaceAll(
    _recordListComparison,
    _indexListComparison,
  );
  if (rewritten.contains('.indexed') || rewritten.contains('(int, dynamic)')) {
    throw const RecordLeftException();
  }
  return rewritten;
}

/// Thrown by [withoutRecords] when Pigeon wrote a record it does not
/// rewrite.
final class RecordLeftException implements Exception {
  /// The exception of a record left in a Dart bridge.
  const RecordLeftException();

  @override
  String toString() =>
      'RecordLeftException: Pigeon wrote a record this script does not '
      'rewrite.';
}

/// The comment and string syntax of a native file.
///
/// Each language carries what sets it apart, so the comment remover asks
/// the language instead of testing which one it is.
enum NativeLanguage {
  /// C and C++: `//`, `/* */` (not nested), raw strings `R"(...)"`.
  c(hasNestedBlockComments: false, hasRawStrings: true, hasCharLiterals: true),

  /// Kotlin: `//`, nested `/* */`, `"""` strings, `${...}` templates.
  kotlin(
    hasNestedBlockComments: true,
    hasRawStrings: false,
    hasCharLiterals: true,
    interpolation: Interpolation(opener: r'${', closer: '}'),
  ),

  /// Swift: `//`, nested `/* */`, `"""` strings, `\(...)` interpolation.
  swift(
    hasNestedBlockComments: true,
    hasRawStrings: false,
    hasCharLiterals: false,
    interpolation: Interpolation(opener: r'\(', closer: ')'),
  );

  /// Whether a `/*` inside a block comment opens a nested one. A language
  /// with nested block comments also has `"""` strings.
  final bool hasNestedBlockComments;

  /// Whether `R"delimiter(...)delimiter"` is a raw string.
  final bool hasRawStrings;

  /// Whether `'` opens a character literal.
  final bool hasCharLiterals;

  /// The interpolation of code inside a string, `null` without one.
  final Interpolation? interpolation;

  const NativeLanguage({
    required this.hasNestedBlockComments,
    required this.hasRawStrings,
    required this.hasCharLiterals,
    this.interpolation,
  });

  /// The language of the native file at [path], from its extension: C or
  /// C++ unless it is a Kotlin or a Swift file.
  factory NativeLanguage.ofPath(String path) => switch (path.split('.').last) {
    'kt' || 'kts' => NativeLanguage.kotlin,
    'swift' => NativeLanguage.swift,
    _ => NativeLanguage.c,
  };

  /// Whether `"""` opens a multiline string.
  bool get hasTripleQuotedStrings => hasNestedBlockComments;
}

/// The delimiters of code interpolated inside a string of a native
/// language.
final class Interpolation {
  /// What opens the interpolation, `${` in Kotlin.
  final String opener;

  /// What closes the interpolation, `}` in Kotlin.
  final String closer;

  /// An interpolation opened by [opener] and closed by [closer].
  const Interpolation({required this.opener, required this.closer});
}

/// [source] without its comments, strings left untouched.
///
/// A line that only held a comment is removed, trailing spaces are trimmed,
/// and runs of blank lines are collapsed to one.
String withoutComments({
  required String source,
  required NativeLanguage language,
}) {
  final stripped = _CommentRemover(source: source, language: language).run();
  return _tidy(original: source, stripped: stripped);
}

/// Walks the source once, copying everything but comments.
final class _CommentRemover {
  final String _source;
  final NativeLanguage _language;
  final StringBuffer _out = StringBuffer();

  /// The index of the next character of [_source] to walk.
  int _at = 0;

  _CommentRemover({required this._source, required this._language});

  /// [_source] without its comments.
  String run() {
    _code(null);
    return _out.toString();
  }

  /// Copies code until [closer] (the end of an interpolation), or the end
  /// of the source when [closer] is null.
  void _code(String? closer) {
    var depth = 0;
    while (_at < _source.length) {
      final char = _source[_at];
      if (closer != null) {
        if (char == _openerOf(closer)) {
          depth++;
        } else if (char == closer) {
          if (depth == 0) return;
          depth--;
        }
      }
      if (_source.startsWith('//', _at)) {
        _skipLineComment();
      } else if (_source.startsWith('/*', _at)) {
        _skipBlockComment();
      } else if (_language.hasRawStrings && _rawStringAt()) {
        _copyRawString();
      } else if (_language.hasTripleQuotedStrings &&
          _source.startsWith('"""', _at)) {
        _copyString('"""');
      } else if (char == '"') {
        _copyString('"');
      } else if (char == "'" && _language.hasCharLiterals) {
        _copyCharLiteral();
      } else {
        _out.write(char);
        _at++;
      }
    }
  }

  /// The bracket that [closer] closes, so that `${a.b()}` in Kotlin ends at
  /// its brace and `\(f(x))` in Swift at its parenthesis.
  static String _openerOf(String closer) => closer == '}' ? '{' : '(';

  void _skipLineComment() {
    final end = _source.indexOf('\n', _at);
    _at = end == -1 ? _source.length : end;
  }

  /// Skips a block comment, keeping its line breaks so that the lines can
  /// be matched with the original ones.
  void _skipBlockComment() {
    final start = _at;
    var depth = 1;
    _at += 2;
    while (_at < _source.length && depth > 0) {
      if (_language.hasNestedBlockComments && _source.startsWith('/*', _at)) {
        depth++;
        _at += 2;
      } else if (_source.startsWith('*/', _at)) {
        depth--;
        _at += 2;
      } else {
        _at++;
      }
    }
    _out.write('\n' * '\n'.allMatches(_source.substring(start, _at)).length);
  }

  bool _rawStringAt() {
    if (!_source.startsWith('R"', _at)) return false;
    final before = _at == 0 ? '' : _source[_at - 1];
    return !RegExp('[A-Za-z0-9_]').hasMatch(before);
  }

  void _copyRawString() {
    final open = _source.indexOf('(', _at);
    final delimiter = _source.substring(_at + 2, open);
    final close = ')$delimiter"';
    final end = _source.indexOf(close, open);
    final stop = end == -1 ? _source.length : end + close.length;
    _out.write(_source.substring(_at, stop));
    _at = stop;
  }

  void _copyCharLiteral() {
    var end = _at + 1;
    while (end < _source.length && _source[end] != "'") {
      end += _source[end] == r'\' ? 2 : 1;
    }
    final stop = end < _source.length ? end + 1 : _source.length;
    _out.write(_source.substring(_at, stop));
    _at = stop;
  }

  /// Copies a string ended by [quote], following escapes and the
  /// interpolations of Kotlin and Swift.
  void _copyString(String quote) {
    _out.write(quote);
    _at += quote.length;
    while (_at < _source.length) {
      if (_source.startsWith(quote, _at)) {
        _out.write(quote);
        _at += quote.length;
        return;
      }
      final char = _source[_at];
      final interpolation = _language.interpolation;
      if (interpolation != null &&
          _source.startsWith(interpolation.opener, _at)) {
        _copyInterpolation(interpolation);
      } else if (char == r'\') {
        _out.write(_source.substring(_at, _at + 2));
        _at += 2;
      } else {
        _out.write(char);
        _at++;
      }
    }
  }

  void _copyInterpolation(Interpolation interpolation) {
    _out.write(interpolation.opener);
    _at += interpolation.opener.length;
    _code(interpolation.closer);
    if (_at < _source.length) {
      _out.write(_source[_at]);
      _at++;
    }
  }
}

/// Drops the lines a removed comment left empty, trims trailing spaces and
/// collapses blank lines, comparing [stripped] line by line with
/// [original].
String _tidy({required String original, required String stripped}) {
  final originalLines = original.split('\n');
  final strippedLines = stripped.split('\n');
  final kept = <String>[];
  for (var index = 0; index < strippedLines.length; index++) {
    final line = strippedLines[index].trimRight();
    final wasContent =
        index < originalLines.length && originalLines[index].trim().isNotEmpty;
    if (line.trim().isEmpty && wasContent) continue;
    kept.add(line);
  }
  final text = kept
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .replaceAllMapped(RegExp(r'([{(])\n\n'), (opening) => '${opening[1]}\n')
      .replaceAllMapped(
        RegExp(r'\n\n(\s*[})])'),
        (closing) => '\n${closing[1]}',
      );
  return '${text.replaceAll(RegExp(r'^\n+|\n+$'), '')}\n';
}
