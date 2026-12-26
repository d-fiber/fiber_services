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

import 'package:flutter_test/flutter_test.dart';

/// A rule the examples of the dartdoc and of the README follow, so that
/// code copied from them is already in the shape the lints ask for.
final class _ExampleRule {
  final String name;
  final RegExp pattern;

  const _ExampleRule({required this.name, required this.pattern});
}

/// An example line that breaks an [_ExampleRule].
final class _Finding {
  final String place;
  final String rule;
  final String line;

  const _Finding({required this.place, required this.rule, required this.line});

  @override
  String toString() => '$place: $rule: $line';
}

final List<_ExampleRule> _rules = <_ExampleRule>[
  _ExampleRule(
    name: 'a preference is a private top-level final',
    pattern: RegExp(
      r'^(static final|final (Preference(?!s)\w*(<[^>]*>)? )?[a-z]\w* =\s*Preference(?!s)\w*(<[^>]*>)?\()',
    ),
  ),
  _ExampleRule(name: 'a service reads the time from its clock', pattern: RegExp(r'DateTime\.now\(\)')),
  _ExampleRule(
    name: 'a closure parameter has no type',
    pattern: RegExp(r'[(,]\s*\((?:[A-Z]\w*\??|int|bool|double)\s+\w+\)\s*(=>|\{)'),
  ),
  _ExampleRule(name: 'a constructor takes one positional parameter at most', pattern: RegExp(r'\(this\.\w+, this\.')),
  _ExampleRule(name: 'a service has no dispose', pattern: RegExp(r'\b(void|Future<void>) dispose\(\)')),
  _ExampleRule(name: 'an observable is exposed with observable()', pattern: RegExp(r'\btoObservable\(')),
  _ExampleRule(name: 'log messages use @Log', pattern: RegExp(r'@LogMessages\b')),
  _ExampleRule(name: 'the package is fiber_services', pattern: RegExp(r'\bservice_core\b')),
];

/// The lines of the ```dart blocks of [lines], with the prefix [prefix]
/// removed, each with its line number.
Map<int, String> _exampleLines({required List<String> lines, required String prefix}) {
  final examples = <int, String>{};
  var isInBlock = false;
  for (var number = 0; number < lines.length; number++) {
    final trimmed = lines[number].trimLeft();
    if (!trimmed.startsWith(prefix.trim())) {
      isInBlock = false;
      continue;
    }
    final text = trimmed.length > prefix.length ? trimmed.substring(prefix.length) : '';
    if (text.trim().startsWith('```')) {
      isInBlock = !isInBlock && text.trim() == '```dart';
      continue;
    }
    if (isInBlock) examples[number + 1] = text;
  }
  return examples;
}

List<_Finding> _findingsOf({required String path, required Map<int, String> examples}) {
  final findings = <_Finding>[];
  for (final entry in examples.entries) {
    for (final rule in _rules) {
      if (rule.pattern.hasMatch(entry.value)) {
        findings.add(_Finding(place: '$path:${entry.key}', rule: rule.name, line: entry.value.trim()));
      }
    }
  }
  return findings;
}

List<File> _sources() =>
    Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart') && !file.path.endsWith('.g.dart'))
        .toList();

void main() {
  test('the examples of the dartdoc follow the rules of a services package', () {
    // Arrange
    final sources = _sources();

    // Act
    final findings = <_Finding>[
      for (final file in sources)
        ..._findingsOf(
          path: file.path,
          examples: _exampleLines(lines: file.readAsLinesSync(), prefix: '/// '),
        ),
    ];

    // Assert
    expect(sources, isNotEmpty);
    expect(findings, isEmpty);
  });

  test('the examples of the README follow the rules of a services package', () {
    // Arrange
    final lines = File('README.md').readAsLinesSync();

    // Act
    final findings = _findingsOf(
      path: 'README.md',
      examples: _exampleLines(lines: lines, prefix: ''),
    );

    // Assert
    expect(findings, isEmpty);
  });

  test('a broken example is reported with its place and its rule', () {
    // Arrange
    final lines = <String>[
      '/// ```dart',
      '/// final theme = PreferenceEnumeration(',
      '/// await lastSyncAt.set(DateTime.now());',
      '/// ```',
      "/// final legal = PreferenceBoolean(key: 'legal');",
    ];

    // Act
    final findings = _findingsOf(
      path: 'a.dart',
      examples: _exampleLines(lines: lines, prefix: '/// '),
    );

    // Assert
    expect(findings.map((finding) => finding.toString()), <String>[
      'a.dart:2: a preference is a private top-level final: final theme = PreferenceEnumeration(',
      'a.dart:3: a service reads the time from its clock: await lastSyncAt.set(DateTime.now());',
    ]);
  });
}
