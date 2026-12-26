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

import '../../support/jobs/builder/jobs_fixture.dart';
import '../../support/jobs/generate_test_jobs.dart';

void main() {
  late JobsFixture fixture;

  setUpAll(() async => fixture = await JobsFixture.create());
  tearDownAll(() => fixture.dispose());

  Future<String?> refusalOf({required String scenario, required String task}) async =>
      (await fixture.build(scenario: scenario, files: {'task.dart': task})).error;

  String backgroundTask({required String body, List<String> imports = const []}) => taskFile(
    body:
        '''
@Job(name: 'resize', isBackground: true)
final class Resize extends JobTask {
  const Resize(this.width);

  final int width;

  @override
  Future<JobOutcome> run(JobContext context) async {
    $body
    return const JobOutcome.done();
  }
}
''',
    imports: imports,
  );

  test('a task of every kind of field is written and compiles', () async {
    // Arrange
    final task = taskFile(
      body: '''
enum Kind { a, b }

extension type const ItemId(int value) implements Object {}

@Job(name: 'upload')
final class Upload extends JobTask {
  const Upload(this.id, this.kind, {this.note, required this.at});

  final ItemId id;
  final Kind kind;
  final String? note;
  final DateTime at;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'every_kind',
      files: {'task.dart': task},
      usage: '''
  final type = registry.types.single;
  type.encode(Upload(const ItemId(1), Kind.b, at: DateTime.utc(2026)));
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains("part of '../../../every_kind/task.dart';"));
    expect(outcome.code, contains('const JobType<Upload> uploadJobType = JobType<Upload>('));
    expect(outcome.code, contains(r'encode: _$encodeUpload,'));
    expect(outcome.code, contains("'id': task.id.value"));
    expect(outcome.code, contains("Kind.values.byName(params['kind'] as String)"));
    expect(outcome.code, contains('at: DateTime.fromMicrosecondsSinceEpoch'));
    expect(outcome.code, contains(r'JobRegistry([$jobs0.uploadJobType])'));
  });

  test('a package without a job writes nothing', () async {
    // Arrange
    const plain = 'final class Plain {}';

    // Act
    final outcome = await fixture.build(scenario: 'no_job', files: {'plain.dart': plain});

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.code, isNull);
  });

  test('the jobs are sorted by name across files', () async {
    // Arrange
    final files = {
      'b.dart': simpleTask(className: 'Beta', name: 'beta'),
      'a.dart': simpleTask(className: 'Alpha', name: 'zeta'),
    };

    // Act
    final outcome = await fixture.build(scenario: 'sorted', files: files);

    // Assert
    expect(outcome.code, contains(r'JobRegistry([$jobs1.betaJobType, $jobs0.alphaJobType])'));
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
  });

  test('a class that is not a JobTask is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job(name: 'plain')
final class Plain {
  const Plain();
}
''',
    );

    // Act
    final error = await refusalOf(scenario: 'not_task', task: task);

    // Assert
    expect(error, contains('does not extend JobTask'));
  });

  test('a class that is not final is refused', () async {
    // Arrange
    final base = simpleTask(className: 'Open', modifier: 'base');
    final abstract = simpleTask(className: 'Shape', modifier: 'abstract final');

    // Act
    final errors = [
      await refusalOf(scenario: 'base_task', task: base),
      await refusalOf(scenario: 'abstract_task', task: abstract),
    ];

    // Assert
    expect(errors, everyElement(contains('is not a final class')));
  });

  test('a private or generic class is refused', () async {
    // Arrange
    final private = simpleTask(className: '_Hidden', constructor: 'const _Hidden();');
    final generic = taskFile(
      body: '''
@Job(name: 'generic')
final class Box<T> extends JobTask {
  const Box();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final privateError = await refusalOf(scenario: 'private_task', task: private);
    final genericError = await refusalOf(scenario: 'generic_task', task: generic);

    // Assert
    expect(privateError, contains('is private'));
    expect(genericError, contains('is generic'));
  });

  test('a name that is not lowercase words is refused', () async {
    // Arrange
    final names = ['UploadPhoto', '1st', 'upload-photo', '', 'a' * 65];

    // Act
    final errors = [
      for (final name in names)
        await refusalOf(
          scenario: 'name_${names.indexOf(name)}',
          task: simpleTask(className: 'Named', name: name),
        ),
    ];

    // Assert
    expect(errors, everyElement(contains('which is no name of a job')));
  });

  test('a class without a const unnamed constructor is refused', () async {
    // Arrange
    final mutable = simpleTask(className: 'Mutable', constructor: 'Mutable(this.count);', members: 'final int count;');
    final named = simpleTask(className: 'Named', constructor: 'const Named.of();');

    // Act
    final errors = [
      await refusalOf(scenario: 'mutable', task: mutable),
      await refusalOf(scenario: 'named_constructor', task: named),
    ];

    // Assert
    expect(errors, everyElement(contains('has no const unnamed constructor')));
  });

  test('a parameter that is not this.field is refused', () async {
    // Arrange
    final task = simpleTask(
      className: 'Computed',
      constructor: 'const Computed(int value) : doubled = value * 2;',
      members: 'final int doubled;',
    );

    // Act
    final error = await refusalOf(scenario: 'computed', task: task);

    // Assert
    expect(error, contains('takes value, which is not `this.value`'));
  });

  test('a field of a type a job cannot keep is refused', () async {
    // Arrange
    final types = ['List<String>', 'Map<String, int>', 'Object', 'Uri', 'Set<int>'];

    // Act
    final errors = [
      for (final type in types)
        await refusalOf(
          scenario: 'type_${types.indexOf(type)}',
          task: simpleTask(className: 'Typed', constructor: 'const Typed(this.value);', members: 'final $type value;'),
        ),
    ];

    // Assert
    expect(errors, everyElement(contains('which a job cannot store')));
  });

  test('an extension type over a nullable value is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
extension type const Maybe(int? value) {}

@Job(name: 'maybe')
final class Holder extends JobTask {
  const Holder(this.value);

  final Maybe value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final error = await refusalOf(scenario: 'nullable_extension', task: task);

    // Assert
    expect(error, contains('which a job cannot store'));
  });

  test('a converter of another type is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
final class Twice extends ColumnConverter<int, int> {
  const Twice();

  @override
  int toSql(int value) => value * 2;

  @override
  int fromSql(int value) => value ~/ 2;
}

@Job(name: 'converted')
final class Converted extends JobTask {
  const Converted(this.value);

  @Convert(Twice())
  final String value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
      imports: ['package:fiber_database/fiber_database.dart'],
    );

    // Act
    final error = await refusalOf(scenario: 'wrong_converter', task: task);

    // Assert
    expect(error, contains('through Twice, which converts a int'));
  });

  test('a converter that stores a bool is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
final class Flag extends ColumnConverter<String, bool> {
  const Flag();

  @override
  bool toSql(String value) => value.isNotEmpty;

  @override
  String fromSql(bool value) => value ? 'x' : '';
}

@Job(name: 'flagged')
final class Flagged extends JobTask {
  const Flagged(this.value);

  @Convert(Flag())
  final String value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
      imports: ['package:fiber_database/fiber_database.dart'],
    );

    // Act
    final error = await refusalOf(scenario: 'bool_converter', task: task);

    // Assert
    expect(error, contains('which stores a bool'));
  });

  test('a converter with a required argument is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
final class Scaled extends ColumnConverter<int, int> {
  const Scaled(this.factor);

  final int factor;

  @override
  int toSql(int value) => value * factor;

  @override
  int fromSql(int value) => value ~/ factor;
}

@Job(name: 'scaled')
final class ScaledTask extends JobTask {
  const ScaledTask(this.value);

  @Convert(Scaled(2))
  final int value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
      imports: ['package:fiber_database/fiber_database.dart'],
    );

    // Act
    final error = await refusalOf(scenario: 'argument_converter', task: task);

    // Assert
    expect(error, contains('const constructor without argument'));
  });

  test('two jobs of one name are refused', () async {
    // Arrange
    final files = {
      'a.dart': simpleTask(className: 'First', name: 'same'),
      'b.dart': simpleTask(className: 'Second', name: 'same'),
    };

    // Act
    final outcome = await fixture.build(scenario: 'duplicate', files: files);

    // Assert
    expect(outcome.error, contains("The job name 'same' is taken by both First and Second"));
  });

  test('a previous name that another job carries is refused', () async {
    // Arrange
    final files = {
      'a.dart': simpleTask(className: 'First', name: 'first', options: ", previousNames: ['second']"),
      'b.dart': simpleTask(className: 'Second', name: 'second'),
    };

    // Act
    final outcome = await fixture.build(scenario: 'previous_clash', files: files);

    // Assert
    expect(outcome.error, contains("The job name 'second' is taken by both First and Second"));
  });

  test('a job that keeps its own name or a malformed one among its previous names is refused', () async {
    // Arrange
    final options = [", previousNames: ['task']", ", previousNames: ['Old-Task']"];

    // Act
    final errors = [
      for (final option in options)
        await refusalOf(
          scenario: 'previous_${options.indexOf(option)}',
          task: simpleTask(className: 'Renamed', options: option),
        ),
    ];

    // Assert
    expect(errors, [contains('keeps its own name'), contains('which is no name of a job')]);
  });

  test('previous names and default values are written and compile', () async {
    // Arrange
    final files = {
      'a.dart': simpleTask(
        className: 'Renamed',
        name: 'renamed',
        options: ", previousNames: ['old_name']",
        constructor: 'const Renamed(this.path, {this.copies = 2 * 3, this.tag});',
        members: 'final String path;\n  final int copies;\n  final String? tag;',
      ),
    };

    // Act
    final outcome = await fixture.build(scenario: 'previous_names', files: files);

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(
      outcome.code,
      allOf(
        contains("previousNames: [JobName('old_name')]"),
        contains("copies: (params.has('copies') ? (params['copies'] as int) : 2 * 3)"),
      ),
    );
  });

  test('two task classes of one name in two libraries both compile', () async {
    // Arrange
    final files = {
      'a.dart': simpleTask(className: 'Same', name: 'first'),
      'b/same.dart': simpleTask(className: 'Same', name: 'second'),
    };

    // Act
    final outcome = await fixture.build(scenario: 'clash', files: files);

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains(r'JobRegistry([$jobs0.sameJobType, $jobs1.sameJobType])'));
  });

  test('a background job is written as such and compiles', () async {
    // Arrange
    final task = backgroundTask(body: 'final pixels = List.filled(width, 0);');

    // Act
    final outcome = await fixture.build(
      scenario: 'background',
      files: {'task.dart': task},
      usage: '''
  assert(registry.types.single.isBackground);
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('isBackground: true,'));
  });

  test('a periodic job is written with the task the queue schedules and compiles', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job(name: 'sync_tasks')
final class SyncTasks extends JobTask {
  const SyncTasks();

  @override
  Duration? get every => const Duration(hours: 6);

  @override
  List<JobRequirement> get requires => const [JobRequirement.network];

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

abstract base class Hourly extends JobTask {
  const Hourly();

  @override
  Duration? get every => const Duration(hours: 1);
}

@Job(name: 'tidy', isBackground: true)
final class Tidy extends Hourly {
  const Tidy();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'periodic',
      files: {'task.dart': task},
      usage: '''
  assert(syncTasksJobType.periodicTask?.every == const Duration(hours: 6));
  assert(tidyJobType.periodicTask?.every == const Duration(hours: 1));
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('periodicTask: SyncTasks(),'));
    expect(outcome.code, contains('periodicTask: Tidy(),'));
  });

  test('a job without every is written without a periodic task', () async {
    // Arrange
    final task = simpleTask(className: 'Plain', name: 'plain');

    // Act
    final outcome = await fixture.build(scenario: 'not_periodic', files: {'task.dart': task});

    // Assert
    expect(outcome.code, isNot(contains('periodicTask')));
  });

  test('a periodic task whose constructor takes parameters is '
      'refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job(name: 'sync_list')
final class SyncList extends JobTask {
  const SyncList(this.listId);

  final int listId;

  @override
  Duration? get every => const Duration(hours: 1);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final error = await refusalOf(scenario: 'periodic_params', task: task);

    // Assert
    expect(error, contains('@Job class SyncList is periodic'));
    expect(error, contains('const SyncList();'));
  });

  test('a background task that logs with Logan is refused', () async {
    // Arrange
    final task = backgroundTask(body: "Logan.info(message: 'resized');", imports: ['package:fiber_log/fiber_log.dart']);

    // Act
    final error = await refusalOf(scenario: 'background_log', task: task);

    // Assert
    expect(error, contains('@Job class Resize runs in a worker isolate'));
    expect(error, contains('Logan, a singleton the app starts'));
  });

  test('a background task that names a widget is refused', () async {
    // Arrange
    final task = backgroundTask(body: "const label = Text('resized');", imports: ['package:flutter/widgets.dart']);

    // Act
    final error = await refusalOf(scenario: 'background_widget', task: task);

    // Assert
    expect(error, contains('Text, from the widgets layer of Flutter'));
  });

  test('a background task that reads the services is refused', () async {
    // Arrange
    final task = backgroundTask(body: 'await Services.photos.resize(width);');

    // Act
    final error = await refusalOf(scenario: 'background_services', task: task);

    // Assert
    expect(error, contains('Services, the services of the app'));
  });

  test('a task of the main isolate may use log, analytika and daemon', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job(name: 'log')
final class LogTask extends JobTask {
  const LogTask();

  @override
  Future<JobOutcome> run(JobContext context) async {
    log.info(message: 'logged');
    analytika.errorShown(const AnalytikaId('failed'));
    final network = await daemon.network.read();
    return network?.isOnline ?? false ? const JobOutcome.done() : const JobOutcome.retry();
  }
}
''',
    );

    // Act
    final outcome = await fixture.build(scenario: 'main_helpers', files: {'task.dart': task});

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
  });

  for (final helper in ['log', 'analytika', 'daemon', 'events']) {
    test('a background task that reads $helper is refused', () async {
      // Arrange
      final task = backgroundTask(body: 'final read = $helper;');

      // Act
      final error = await refusalOf(scenario: 'background_$helper', task: task);

      // Assert
      expect(error, contains('@Job class Resize runs in a worker isolate (isBackground: true) but reads $helper'));
    });
  }

  String serviceFile({required String job, String service = 'BackupService'}) => taskFile(
    body:
        '''
abstract interface class BackupService {
  Future<void> backUp();
}

abstract interface class OtherService {}

@Service()
final class BackupServiceImpl extends ServiceImpl implements BackupService {
  @override
  Future<void> backUp() async {}
}

$job
''',
  );

  test('a job reads the service of its file, written in its part', () async {
    // Arrange
    final file = serviceFile(
      job: '''
@Job(name: 'daily_backup')
final class DailyBackup extends JobTask {
  const DailyBackup();

  @override
  Duration? get every => const Duration(days: 1);

  @override
  Future<JobOutcome> run(JobContext context) async {
    await context.service<BackupService>().backUp();
    return const JobOutcome.done();
  }
}
''',
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'service',
      files: {'backup_service.dart': file},
      usage: '  assert(dailyBackupJobType.serviceType == BackupService);',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('serviceType: BackupService,'));
  });

  test('a job that reads another service than the one of its file is refused', () async {
    // Arrange
    final file = serviceFile(
      job: '''
@Job(name: 'other')
final class Other extends JobTask {
  const Other();

  @override
  Future<JobOutcome> run(JobContext context) async {
    context.service<OtherService>();
    return const JobOutcome.done();
  }
}
''',
    );

    // Act
    final error = await refusalOf(scenario: 'other_service', task: file);

    // Assert
    expect(error, contains('reads context.service<OtherService>(), but a job reads the service of its file only'));
    expect(error, contains('context.service<BackupService>()'));
  });

  test('a job of a file without a service that reads one is refused', () async {
    // Arrange
    final task = simpleTask(
      className: 'Lonely',
      name: 'lonely',
      members: '''
  Object read(JobContext context) => context.service<Object>();
''',
    );

    // Act
    final error = await refusalOf(scenario: 'no_service', task: task);

    // Assert
    expect(error, contains('but its file declares no service'));
  });

  test('a background job that reads its service is refused', () async {
    // Arrange
    final file = serviceFile(
      job: '''
@Job(name: 'heavy', isBackground: true)
final class Heavy extends JobTask {
  const Heavy();

  @override
  Future<JobOutcome> run(JobContext context) async {
    await context.service<BackupService>().backUp();
    return const JobOutcome.done();
  }
}
''',
    );

    // Act
    final error = await refusalOf(scenario: 'background_service', task: file);

    // Assert
    expect(error, contains('(isBackground: true) but reads context.service'));
  });

  String queueFile(String use) => taskFile(
    body:
        '''
@Service()
final class BackupServiceImpl extends ServiceImpl {
  Future<Object?> use() async => $use;
}

@Job(name: 'upload_backup')
final class UploadBackup extends JobTask {
  const UploadBackup(this.name);

  final String name;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

@Job(name: 'daily_backup')
final class DailyBackup extends JobTask {
  const DailyBackup();

  @override
  Duration? get every => const Duration(days: 1);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
  );

  test('a service adds the jobs of its file through jobs, under its folder', () async {
    // Arrange
    final file = queueFile(
      "[await jobs.queue.uploadBackup.add(task: const UploadBackup('a'), after: const []), jobs.queue.dailyBackup.key]",
    );

    // Act
    final outcome = await fixture.build(scenario: 'queue', files: {'backup_service.dart': file});

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('JobQueue<UploadBackup> get uploadBackup =>'));
    expect(
      outcome.code,
      contains(
        "PeriodicJob<DailyBackup> get dailyBackup => const PeriodicJob<DailyBackup>.internal(JobKey('daily_backup'));",
      ),
    );
  });

  test('the member of a periodic job reads it, and has no add', () async {
    // Arrange
    final reads = queueFile('jobs.periodicRead.dailyBackup.info.value');
    final adds = queueFile('jobs.periodicAdd.dailyBackup.add(task: const DailyBackup())');

    // Act
    final read = await fixture.build(scenario: 'periodic_read', files: {'backup_service.dart': reads});
    final added = await fixture.build(scenario: 'periodic_add', files: {'backup_service.dart': adds});

    // Assert
    expect(read.compileErrors, isEmpty, reason: '$read');
    expect(
      added.compileErrors.join('\n'),
      contains("The member 'add' isn't defined for the type 'PeriodicJob<DailyBackup>'"),
    );
  });

  test('another file does not see the jobs of a file', () async {
    // Arrange
    final file = queueFile('null');

    // Act
    final outcome = await fixture.build(
      scenario: 'other_file',
      files: {'backup_service.dart': file},
      usage: "  const JobsWriter().otherFile.uploadBackup.add(task: const UploadBackup('a'));",
    );

    // Assert
    expect(outcome.compileErrors.join('\n'), contains("The member 'otherFile' isn't defined"));
  });

  test('a folder named like a member of JobsWriter is refused', () async {
    // Arrange
    final file = queueFile('null');

    // Act
    final error = (await fixture.build(scenario: 'pending', files: {'backup_service.dart': file})).error;

    // Assert
    expect(error, contains('The folder pending of the @Job class UploadBackup gives the member pending under jobs'));
    expect(error, contains('rename the folder'));
  });

  test('a file of jobs without the part of its jobs is refused', () async {
    // Arrange
    final task = simpleTask(className: 'Partless', name: 'partless');

    // Act
    final outcome = await fixture.build(scenario: 'partless', files: {'task.dart': task}, isPartAdded: false);

    // Assert
    expect(
      outcome.error,
      contains("task.dart holds the @Job class Partless: add part '../gen/jobs/partless/task.g.dart';"),
    );
  });

  test('a file that imports fiber_services behind a prefix gets a part that compiles', () async {
    // Arrange
    const task = '''
import 'dart:typed_data';

import 'package:fiber_services/fiber_services.dart' as fs;

enum Size { small, large }

@fs.Job(name: 'prefixed', isBackground: true)
final class Prefixed extends fs.JobTask {
  const Prefixed(this.size, this.bytes);

  final Size size;
  final Uint8List bytes;

  @override
  Future<fs.JobOutcome> run(fs.JobContext context) async => const fs.JobOutcome.done();
}
''';

    // Act
    final outcome = await fixture.build(scenario: 'prefixed', files: {'task.dart': task});

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('const fs.JobType<Prefixed> prefixedJobType = fs.JobType<Prefixed>('));
    expect(outcome.code, contains('fs.JobParams.bytesToJson(task.bytes)'));
  });

  test('the parts of the tasks of the tests are up to date', () async {
    // Act
    final generated = await generateTestJobs();

    // Assert
    expect(generated, isNotEmpty);
    for (final MapEntry(key: path, value: part) in generated.entries) {
      expect(File(path).readAsStringSync(), part, reason: path);
    }
  });
}
