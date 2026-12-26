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

import 'package:fiber_services/src/tooling/commands/fix/migrations/job_migration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String _path = 'lib/src/backup/backup_service.dart';

String _migrate({required String source, String path = _path}) =>
    JobMigration.migrate(source: source, path: path, registryClass: 'ServicesJobs');

void main() {
  test('a background job takes isBackground, and its file declares its part', () {
    // Arrange
    const source = """
import 'package:fiber_services/fiber_services.dart';

@Job.background('hash')
final class Hash extends JobTask {
  const Hash(this.path);

  final String path;
}
""";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, """
import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/backup/backup_service.g.dart';

@Job(name: 'hash', isBackground: true)
final class Hash extends JobTask {
  const Hash(this.path);

  final String path;
}
""");
  });

  test('every moves from the annotation to a getter below the constructor', () {
    // Arrange
    const source = """
import 'package:fiber_services/fiber_services.dart';

part '../../gen/log/backup/backup_service.g.dart';

@Job.background('daily_backup', every: Duration(days: 1))
final class DailyBackup extends JobTask {
  const DailyBackup();

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

@Job('sync', every: syncInterval)
final class Sync extends JobTask {
  const Sync();
}
""";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, """
import 'package:fiber_services/fiber_services.dart';

part '../../gen/log/backup/backup_service.g.dart';
part '../../gen/jobs/backup/backup_service.g.dart';

@Job(name: 'daily_backup', isBackground: true)
final class DailyBackup extends JobTask {
  const DailyBackup();

  @override
  Duration? get every => const Duration(days: 1);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

@Job(name: 'sync')
final class Sync extends JobTask {
  const Sync();

  @override
  Duration? get every => syncInterval;
}
""");
  });

  test('a job behind an import prefix keeps its prefix', () {
    // Arrange
    const source = """
import 'package:fiber_services/fiber_services.dart' as fs;

part '../../gen/jobs/backup/backup_service.g.dart';

@fs.Job.background('hash', every: Duration(hours: 1))
final class Hash extends fs.JobTask {
  const Hash();
}
""";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, contains("@fs.Job(name: 'hash', isBackground: true)"));
    expect(migrated, contains('  Duration? get every => const Duration(hours: 1);'));
    expect(RegExp('part ').allMatches(migrated), hasLength(1));
  });

  test('the name of a job moves to name:', () {
    // Arrange
    const source = "@Job('upload_backup')\nfinal class UploadBackup extends JobTask {}\n";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, contains("@Job(name: 'upload_backup')"));
  });

  test('a file in the shape of fiber_services 11 is left as it is', () {
    // Arrange
    const source = """
import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/backup/backup_service.g.dart';

@Job(name: 'upload_backup')
final class UploadBackup extends JobTask {
  const UploadBackup();
}
""";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, source);
  });

  test('a file without a job gets no part', () {
    // Arrange
    const source = "import 'package:fiber_services/fiber_services.dart';\n\nfinal class Job2 {}\n";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, source);
  });

  test('a test that read the old registry reads FiberServices.jobRegistry', () {
    // Arrange
    const source = """
import 'package:fiber_services/testing.dart';
import 'package:services/gen/jobs.g.dart';

void main() => setUp(() => startJobsForTest(registry: ServicesJobs.registry));
""";

    // Act
    final migrated = _migrate(source: source, path: 'test/jobs_test.dart');

    // Assert
    expect(migrated, """
import 'package:fiber_services/testing.dart';
import 'package:services/gen/services.g.dart';

void main() => setUp(() => startJobsForTest(registry: FiberServices.jobRegistry));
""");
  });

  test('a service adds, cancels, retries and reads the jobs through jobs', () {
    // Arrange
    const source = r"""
import 'package:fiber_services/fiber_services.dart';

part '../../gen/jobs/backup/backup_service.g.dart';

@Service()
final class BackupServiceImpl extends ServiceImpl implements BackupService {
  @override
  Future<void> backUp(String name) async {
    final compress = await Jobs.enqueue(task: CompressBackup(name));
    await Jobs.enqueue(task: UploadBackup('$name.gz'), after: [compress], runAt: later);
  }

  static Future<JobId> outside() => Jobs.enqueue(task: const UploadBackup('x'));
}

extension on BackupServiceImpl {
  Future<bool> stop(JobId id) => Jobs.cancel(id);

  Future<void> again(JobId id) => Jobs.retry(id);

  Observable<int> readPending() => Jobs.pending.count;

  Future<JobId> daily() => Jobs.enqueue(task: const DailyBackup());

  Future<JobId> foreign() => Jobs.enqueue(task: OtherTask());
}

Future<JobId> helper() => Jobs.enqueue(task: const UploadBackup('y'));

@Job('compress_backup')
final class CompressBackup extends JobTask {
  const CompressBackup(this.name);

  final String name;
}

@Job('upload_backup')
final class UploadBackup extends JobTask {
  const UploadBackup(this.name);

  final String name;
}

@Job('daily_backup', every: Duration(days: 1))
final class DailyBackup extends JobTask {
  const DailyBackup();
}
""";

    // Act
    final migrated = _migrate(source: source);

    // Assert
    expect(migrated, contains('final compress = await jobs.backup.compressBackup.add(task: CompressBackup(name));'));
    expect(
      migrated,
      contains(r"await jobs.backup.uploadBackup.add(task: UploadBackup('$name.gz'), after: [compress], runAt: later);"),
    );
    expect(migrated, contains("static Future<JobId> outside() => Jobs.enqueue(task: const UploadBackup('x'));"));
    expect(migrated, contains('Future<bool> stop(JobId id) => jobs.cancel(id);'));
    expect(migrated, contains('Future<void> again(JobId id) => jobs.retry(id);'));
    expect(migrated, contains('Observable<int> readPending() => jobs.pending.count;'));
    expect(migrated, contains('Future<JobId> daily() => Jobs.enqueue(task: const DailyBackup());'));
    expect(migrated, contains('Future<JobId> foreign() => Jobs.enqueue(task: OtherTask());'));
    expect(migrated, contains("Future<JobId> helper() => Jobs.enqueue(task: const UploadBackup('y'));"));
  });

  test('a service at the root of src adds its jobs right under jobs', () {
    // Arrange
    const source = """
@Service()
final class WorkServiceImpl extends ServiceImpl {
  Future<JobId> hash(int size) => Jobs.enqueue(task: HashJob(size));
}

@Job('hash', isBackground: true)
final class HashJob extends JobTask {
  const HashJob(this.size);

  final int size;
}
""";

    // Act
    final migrated = _migrate(source: source, path: 'lib/src/work_service.dart');

    // Assert
    expect(migrated, contains('Future<JobId> hash(int size) => jobs.hashJob.add(task: HashJob(size));'));
  });

  test('the run migrates the package and deletes the old registry', () {
    // Arrange
    final root = Directory.systemTemp.createTempSync('job_migration_');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync('name: services\n');
    final task = File(p.join(root.path, _path))
      ..createSync(recursive: true)
      ..writeAsStringSync("@Job.background('hash')\nfinal class Hash extends JobTask {}\n");
    final old = File(p.join(root.path, JobMigration.oldRegistryFile))
      ..createSync(recursive: true)
      ..writeAsStringSync('// old');

    // Act
    final isChanged = JobMigration(root).run();
    final isChangedAgain = JobMigration(root).run();

    // Assert
    expect(isChanged, isTrue);
    expect(isChangedAgain, isFalse);
    expect(old.existsSync(), isFalse);
    expect(task.readAsStringSync(), contains("@Job(name: 'hash', isBackground: true)"));
    expect(task.readAsStringSync(), startsWith("part '../../gen/jobs/backup/backup_service.g.dart';\n\n@Job("));
  });
}
