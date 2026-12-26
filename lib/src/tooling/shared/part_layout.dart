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

import 'package:path/path.dart' as p;

/// Where a builder writes the parts of the files of a package: under
/// `lib/` and `test/`, in [folder], in the same tree as the files below
/// `src/features/`, or else below `src/`.
///
/// ```dart
/// const PartLayout('gen/jobs').pathOf('lib/src/backup/backup_service.dart');
/// // 'lib/gen/jobs/backup/backup_service.g.dart'
/// ```
final class PartLayout {
  /// The folder of the parts, relative to `lib/` and to `test/`, such as
  /// `gen/jobs`.
  final String folder;

  /// The layout of the parts written in [folder].
  const PartLayout(this.folder);

  /// The path of the part of the file [path], both relative to the root of
  /// the package: `lib/src/backup/backup_service.dart` gives
  /// `lib/<folder>/backup/backup_service.g.dart`. Null when [path] is
  /// neither in `lib/` nor in `test/`.
  String? pathOf(String path) {
    final parts = p.posix.split(path);
    if (parts.length < 2 || !(parts.first == 'lib' || parts.first == 'test')) return null;
    final folders = parts.sublist(1, parts.length - 1);
    final isSrc = folders.isNotEmpty && folders.first == 'src';
    final isFeatures = isSrc && folders.length > 1 && folders[1] == 'features';
    return p.posix.joinAll([
      parts.first,
      ...p.posix.split(folder),
      ...folders.skip(isFeatures ? 2 : (isSrc ? 1 : 0)),
      '${p.posix.basenameWithoutExtension(parts.last)}.g.dart',
    ]);
  }

  /// The folders of the file [path], relative to the root of its package,
  /// which lead to its jobs under `jobs`, as to its services under
  /// `Services`: those between `lib/` or `test/` and the file, a first `src`
  /// skipped. `lib/src/backup/backup_service.dart` gives `[backup]`.
  static List<String> foldersOf(String path) {
    final folders = p.posix.split(p.posix.dirname(path)).skip(1).toList();
    return folders.firstOrNull == 'src' ? folders.sublist(1) : folders;
  }
}
