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

import 'package:fiber_services/src/core/jobs/builder/writing/jobs_writer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/jobs/builder/jobs_fixture.dart';
import '../../support/jobs/generate_test_jobs.dart';

void main() {
  late JobsFixture fixture;

  setUpAll(() async => fixture = await JobsFixture.create());
  tearDownAll(() => fixture.dispose());

  Future<String?> refusalOf({
    required String scenario,
    required String task,
  }) async => (await fixture.build(
    scenario: scenario,
    files: {'task.dart': task},
  )).error;

  test('a task of every kind of field is written and compiles', () async {
    // Arrange
    final task = taskFile(
      body: '''
enum Kind { a, b }

extension type const ItemId(int value) implements Object {}

@Job('upload')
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
  final type = AppJobs.registry.types.single;
  type.encode(Upload(const ItemId(1), Kind.b, at: DateTime.utc(2026)));
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(
      outcome.code,
      contains("JobType<Upload>(\n      name: JobName('upload')"),
    );
    expect(outcome.code, contains("'id': task.id.value"));
    expect(
      outcome.code,
      contains("Kind.values.byName(params['kind'] as String)"),
    );
    expect(outcome.code, contains('at: DateTime.fromMicrosecondsSinceEpoch'));
    expect(outcome.code, isNot(contains("import 'dart:convert';")));
  });

  test('a package without a job writes nothing', () async {
    // Arrange
    const plain = 'final class Plain {}';

    // Act
    final outcome = await fixture.build(
      scenario: 'no_job',
      files: {'plain.dart': plain},
    );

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
    final code = outcome.code!;
    expect(
      code.indexOf("JobName('beta')"),
      lessThan(code.indexOf("JobName('zeta')")),
    );
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
  });

  test('a class that is not a JobTask is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job('plain')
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
    final private = simpleTask(
      className: '_Hidden',
      constructor: 'const _Hidden();',
    );
    final generic = taskFile(
      body: '''
@Job('generic')
final class Box<T> extends JobTask {
  const Box();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final privateError = await refusalOf(
      scenario: 'private_task',
      task: private,
    );
    final genericError = await refusalOf(
      scenario: 'generic_task',
      task: generic,
    );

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
    final mutable = simpleTask(
      className: 'Mutable',
      constructor: 'Mutable(this.count);',
      members: 'final int count;',
    );
    final named = simpleTask(
      className: 'Named',
      constructor: 'const Named.of();',
    );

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
    final types = [
      'List<String>',
      'Map<String, int>',
      'Object',
      'Uri',
      'Set<int>',
    ];

    // Act
    final errors = [
      for (final type in types)
        await refusalOf(
          scenario: 'type_${types.indexOf(type)}',
          task: simpleTask(
            className: 'Typed',
            constructor: 'const Typed(this.value);',
            members: 'final $type value;',
          ),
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

@Job('maybe')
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

@Job('converted')
final class Converted extends JobTask {
  const Converted(this.value);

  @Convert(Twice())
  final String value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
      imports: ['package:fiber_database/database.dart'],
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

@Job('flagged')
final class Flagged extends JobTask {
  const Flagged(this.value);

  @Convert(Flag())
  final String value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
      imports: ['package:fiber_database/database.dart'],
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

@Job('scaled')
final class ScaledTask extends JobTask {
  const ScaledTask(this.value);

  @Convert(Scaled(2))
  final int value;

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
      imports: ['package:fiber_database/database.dart'],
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
    expect(outcome.error, contains("@Job('same') names both First and Second"));
  });

  test('two types of one name in two libraries are refused', () async {
    // Arrange
    final files = {
      'a.dart': simpleTask(className: 'Same', name: 'first'),
      'b/same.dart': simpleTask(className: 'Same', name: 'second'),
    };

    // Act
    final outcome = await fixture.build(scenario: 'clash', files: files);

    // Assert
    expect(outcome.error, contains('names Same of'));
  });

  test('a task named like the registry class is refused', () async {
    // Arrange
    final task = simpleTask(className: 'AppJobs', name: 'app_jobs');

    // Act
    final error = await refusalOf(scenario: 'registry_clash', task: task);

    // Assert
    expect(error, contains('names AppJobs of'));
  });

  String backgroundTask({
    required String body,
    List<String> imports = const [],
  }) => taskFile(
    body:
        '''
@Job.background('resize')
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

  test('a background job is written with its runner and compiles', () async {
    // Arrange
    final task = backgroundTask(body: 'final pixels = List.filled(width, 0);');

    // Act
    final outcome = await fixture.build(
      scenario: 'background',
      files: {'task.dart': task},
      usage: '''
  final type = AppJobs.registry.types.single;
  assert(type.runner == JobRunner.background);
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('runner: JobRunner.background'));
    expect(outcome.code, contains('show JobName, JobParams, JobRegistry, '));
    expect(outcome.code, contains('JobRunner'));
  });

  test('a periodic job is written with its interval and compiles', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job('sync_tasks', every: Duration(hours: 6))
final class SyncTasks extends JobTask {
  const SyncTasks();

  @override
  List<JobRequirement> get requires => const [JobRequirement.network];

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

@Job.background('tidy', every: Duration(minutes: 90))
final class Tidy extends JobTask {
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
  final types = AppJobs.registry.types;
  assert(types.first.every == const Duration(hours: 6));
  assert(types.last.every == const Duration(minutes: 90));
''',
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
    expect(outcome.code, contains('every: Duration(hours: 6)'));
    expect(outcome.code, contains('every: Duration(minutes: 90)'));
  });

  test('a job without every is written without an interval', () async {
    // Arrange
    final task = simpleTask(className: 'Plain', name: 'plain');

    // Act
    final outcome = await fixture.build(
      scenario: 'not_periodic',
      files: {'task.dart': task},
    );

    // Assert
    expect(outcome.code, isNot(contains('every:')));
  });

  test('a periodic task whose constructor takes parameters is '
      'refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job('sync_list', every: Duration(hours: 1))
final class SyncList extends JobTask {
  const SyncList(this.listId);

  final int listId;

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

  test('a periodic interval that is not positive is refused', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job('stalled', every: Duration.zero)
final class Stalled extends JobTask {
  const Stalled();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}
''',
    );

    // Act
    final error = await refusalOf(scenario: 'periodic_zero', task: task);

    // Assert
    expect(error, contains('which is not a positive interval'));
  });

  test('a registry without a background job does not import its '
      'runner', () async {
    // Arrange
    final task = simpleTask(className: 'Plain', name: 'plain');

    // Act
    final outcome = await fixture.build(
      scenario: 'main_only',
      files: {'task.dart': task},
    );

    // Assert
    expect(outcome.code, isNot(contains('JobRunner')));
  });

  test('a background task that logs with Logan is refused', () async {
    // Arrange
    final task = backgroundTask(
      body: "Logan.info(message: 'resized');",
      imports: ['package:fiber_logan/logan.dart'],
    );

    // Act
    final error = await refusalOf(scenario: 'background_logan', task: task);

    // Assert
    expect(error, contains('@Job class Resize runs in a worker isolate'));
    expect(error, contains('Logan, a singleton the app starts'));
  });

  test('a background task that names a widget is refused', () async {
    // Arrange
    final task = backgroundTask(
      body: "const label = Text('resized');",
      imports: ['package:flutter/widgets.dart'],
    );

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

  test('a task of the main isolate may log with Logan', () async {
    // Arrange
    final task = taskFile(
      body: '''
@Job('log')
final class Log extends JobTask {
  const Log();

  @override
  Future<JobOutcome> run(JobContext context) async {
    Logan.info('logged');
    return const JobOutcome.done();
  }
}
''',
      imports: ['package:fiber_logan/logan.dart'],
    );

    // Act
    final outcome = await fixture.build(
      scenario: 'main_logan',
      files: {'task.dart': task},
    );

    // Assert
    expect(outcome.error, isNull);
    expect(outcome.compileErrors, isEmpty, reason: '$outcome');
  });

  test('the registry is named after its package', () {
    // Arrange
    final packages = ['services', 'my_app', 'a__b'];

    // Act
    final names = packages.map(registryClassOf);

    // Assert
    expect(names, ['ServicesJobs', 'MyAppJobs', 'ABJobs']);
  });

  test('the registry of the tests is up to date', () async {
    // Arrange
    final written = File(testJobsPath).readAsStringSync();

    // Act
    final generated = await generateTestJobs();

    // Assert
    expect(written, generated);
  });
}
