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

import 'package:fiber_services/src/tooling/commands/fix/build_inputs.dart';
import 'package:fiber_services/src/tooling/commands/fix/services_fix_command.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String _group = '''
@Log(tag: 'tasks')
abstract final class TasksLogs {
  @InfoLog('Task added.')
  void added();
}
''';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('services_fix_'));

  tearDown(() => root.deleteSync(recursive: true));

  void write({required String path, required String content}) => File(p.join(root.path, 'lib', path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  group('BuildInputs', () {
    test('reads the parts and the groups of log messages, not the rest', () {
      // Arrange
      const content = "import 'a.dart';\n\npart '../../gen/log/tasks.g.dart';\n\n$_group\nfinal class Other {}\n";

      // Act
      final inputs = BuildInputs.inputsOf(content);

      // Assert
      expect(inputs, "part '../../gen/log/tasks.g.dart';\n${_group.trimRight()}");
    });

    test('reads the groups of analytics events', () {
      // Arrange
      const group =
          "@Analytics(tag: 'payment')\nabstract final class PaymentAnalytics {\n  @Track()\n  void paid();\n}";
      const content = "import 'a.dart';\n\n$group\nfinal class Other {}\n";

      // Act
      final inputs = BuildInputs.inputsOf(content);

      // Assert
      expect(inputs, group);
    });

    test('leaves the generated files out', () {
      // Arrange
      write(path: 'gen/log/tasks.g.dart', content: _group);
      write(path: 'src/tasks/tasks.g.dart', content: _group);

      // Act
      final inputs = BuildInputs.of(Directory(p.join(root.path, 'lib')));

      // Assert
      expect(inputs.files, isEmpty);
    });

    test('differs once a message is added to a group', () {
      // Arrange
      write(path: 'src/tasks/task_service.dart', content: _group);
      final lib = Directory(p.join(root.path, 'lib'));
      final before = BuildInputs.of(lib);

      // Act
      write(
        path: 'src/tasks/task_service.dart',
        content: _group.replaceFirst('}', "  @InfoLog('Task removed.')\n  void removed();\n}"),
      );

      // Assert
      expect(BuildInputs.of(lib).isSameAs(before), isFalse);
      expect(BuildInputs.of(lib).isSameAs(BuildInputs.of(lib)), isTrue);
    });

    test('lists the parts whose file the build has not written', () {
      // Arrange
      write(path: 'src/tasks/task_service.dart', content: "part '../../gen/log/tasks/task_service.g.dart';\n");
      write(path: 'src/clock/clock_service.dart', content: "part '../../gen/log/clock/clock_service.g.dart';\n");
      write(path: 'gen/log/clock/clock_service.g.dart', content: '');

      // Act
      final missing = BuildInputs.missingPartsOf(Directory(p.join(root.path, 'lib')));

      // Assert
      expect(missing, [p.join('gen', 'log', 'tasks', 'task_service.g.dart')]);
    });
  });

  group('ServicesFixCommand', () {
    test('fixes once when the fixes change no log message', () async {
      // Arrange
      final calls = <String>[];
      final command = ServicesFixCommand(
        directory: root,
        fix: (arguments) async {
          calls.add('fix ${arguments.join(' ')}');
          return 0;
        },
        build: () async {
          calls.add('build');
          return 0;
        },
        write: (_) {},
      );

      // Act
      final code = await command.run(['lib/src']);

      // Assert
      expect(code, 0);
      expect(calls, ['fix lib/src']);
    });

    test('builds, then fixes again, when a fix writes a group of log messages', () async {
      // Arrange
      final calls = <String>[];
      final command = ServicesFixCommand(
        directory: root,
        fix: (_) async {
          calls.add('fix');
          if (calls.length == 1) {
            write(
              path: 'src/tasks/task_service.dart',
              content: "part '../../gen/log/tasks/task_service.g.dart';\n\n$_group",
            );
          }
          return 0;
        },
        build: () async {
          calls.add('build');
          write(path: 'gen/log/tasks/task_service.g.dart', content: '');
          return 0;
        },
        write: (_) {},
      );

      // Act
      final code = await command.run(const []);

      // Assert
      expect(code, 0);
      expect(calls, ['fix', 'build', 'fix']);
    });

    test('builds first when a part has no file yet', () async {
      // Arrange
      write(path: 'src/tasks/task_service.dart', content: "part '../../gen/log/tasks/task_service.g.dart';\n");
      final calls = <String>[];
      final messages = <String>[];
      final command = ServicesFixCommand(
        directory: root,
        fix: (_) async {
          calls.add('fix');
          return 0;
        },
        build: () async {
          calls.add('build');
          return 0;
        },
        write: messages.add,
      );

      // Act
      await command.run(const []);

      // Assert
      expect(calls, ['build', 'fix']);
      expect(messages.single, contains(p.join('gen', 'log', 'tasks', 'task_service.g.dart')));
    });

    test('moves the jobs to the shape of fiber_services 4, then builds before it fixes', () async {
      // Arrange
      write(
        path: 'src/backup/backup_service.dart',
        content: "@Job.background('hash')\nfinal class Hash extends JobTask {}\n",
      );
      final calls = <String>[];
      final messages = <String>[];
      final command = ServicesFixCommand(
        directory: root,
        fix: (_) async {
          calls.add('fix');
          return 0;
        },
        build: () async {
          calls.add('build');
          write(path: 'gen/jobs/backup/backup_service.g.dart', content: '');
          return 0;
        },
        write: messages.add,
      );

      // Act
      final code = await command.run(const []);

      // Assert
      expect(code, 0);
      expect(calls, ['build', 'fix']);
      expect(messages.first, contains('fiber_services 4'));
      expect(
        File(p.join(root.path, 'lib', 'src', 'backup', 'backup_service.dart')).readAsStringSync(),
        "part '../../gen/jobs/backup/backup_service.g.dart';\n\n@Job(name: 'hash', isBackground: true)\n"
        'final class Hash extends JobTask {}\n',
      );
    });

    test('stops at the first build that fails', () async {
      // Arrange
      var fixes = 0;
      final command = ServicesFixCommand(
        directory: root,
        fix: (_) async {
          fixes++;
          write(path: 'src/tasks/task_service.dart', content: '$_group// $fixes\n');
          return 0;
        },
        build: () async => 2,
        write: (_) {},
      );

      // Act
      final code = await command.run(const []);

      // Assert
      expect(code, 2);
      expect(fixes, 1);
    });

    test('gives up after the most builds when the logs keep changing', () async {
      // Arrange
      var fixes = 0;
      final messages = <String>[];
      final command = ServicesFixCommand(
        directory: root,
        fix: (_) async {
          fixes++;
          write(path: 'src/tasks/task_service.dart', content: _group.replaceFirst('Task added.', 'Task added $fixes.'));
          return 0;
        },
        build: () async => 0,
        write: messages.add,
      );

      // Act
      final code = await command.run(const []);

      // Assert
      expect(code, 1);
      expect(fixes, ServicesFixCommand.maxBuilds + 1);
      expect(messages.last, contains('still change'));
    });

    test('returns the code of a fix that fails', () async {
      // Arrange
      final command = ServicesFixCommand(directory: root, fix: (_) async => 1, build: () async => 0, write: (_) {});

      // Act
      final code = await command.run(const []);

      // Assert
      expect(code, 1);
    });

    test('passes the help on without building', () async {
      // Arrange
      write(path: 'src/tasks/task_service.dart', content: "part '../../gen/log/tasks/task_service.g.dart';\n");
      var builds = 0;
      final command = ServicesFixCommand(
        directory: root,
        fix: (_) async => 0,
        build: () async {
          builds++;
          return 0;
        },
        write: (_) {},
      );

      // Act
      await command.run(const ['--help']);

      // Assert
      expect(builds, 0);
    });
  });
}
