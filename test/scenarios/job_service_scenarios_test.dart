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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';

import 'support/backup/backup_service.dart';
import 'support/backup/backup_services.g.dart';
import 'support/backup/generate_backup_services.dart';

const AppInfo _app = AppInfo(name: 'Backup', packageName: 'dev.fiber.backup', version: '1.0.0', buildNumber: '1');

/// A backup that only counts, which a test registers in place of the real
/// one.
final class FakeBackupService implements BackupService {
  @override
  int count = 0;

  @override
  Future<void> backUp() async => count++;

  @override
  Future<JobId> report() => throw UnsupportedError('The fake reports nothing.');
}

DeviceState _device({required bool isOnline}) => DeviceState(
  app: _app,
  hardware: DeviceHardware.unknown,
  network: DeviceNetwork(kind: null, isOnline: isOnline, isMetered: false),
);

/// The state of the job [id] once it ran.
JobState? _stateOf(JobId id) => Jobs.byId(id).value?.state;

void main() {
  tearDown(() async {
    Daemon.instance.debugOverride(null);
    await Jobs.dispose();
    await Services.reset();
    await FiberServices.reset();
    Database.reset();
  });

  test('the generated file of these scenarios is the one the builder writes now', () {
    // Arrange
    final file = File(backupServicesPath);

    // Act
    final written = writeBackupServices();

    // Assert
    expect(
      file.readAsStringSync(),
      written,
      reason: 'Run dart run test/scenarios/support/backup/generate_backup_services.dart',
    );
  });

  test('a periodic job reads the service the app started', () async {
    // Arrange
    await FiberServices.startForTest();

    // Act
    await Jobs.idle;

    // Assert
    expect(Services.backup.count, 1);
  });

  test('a periodic job reads the fake a test registered', () async {
    // Arrange
    final fake = FakeBackupService();
    Services.register<BackupService>(service: fake);

    // Act
    await startJobsForTest(registry: FiberServices.jobRegistry, services: FiberServices.jobService);
    await Jobs.idle;

    // Assert
    expect(fake.count, 1);
  });

  test('a job writes to the logs and the analytics of the app', () async {
    // Arrange
    await FiberServices.startForTest();
    await Analytika.initialize();
    await Jobs.idle;

    // Act
    final id = await Jobs.enqueue(task: const ReportBackup());
    await Jobs.idle;

    // Assert
    expect(_stateOf(id), JobState.done);
    expect(Logan.logs.messagesOfCurrentRun, contains('Backups so far: 1.'));
    expect(Services.analytika.backup.reported.sent, [const BackupReportedSent(backups: 1)]);
    expect(Analytika.events.namesOfCurrentSession, contains(const AnalytikaEventName('backup_reported')));
  });

  test('a job a service adds through jobs is queued and followed by Jobs.byId', () async {
    // Arrange
    await FiberServices.startForTest();
    await Jobs.idle;

    // Act
    final id = await Services.backup.report();
    final queued = Jobs.byId(id).value;
    await Jobs.idle;

    // Assert
    expect(queued?.name, const JobName('report_backup'));
    expect(queued?.state, isIn([JobState.queued, JobState.running]));
    expect(_stateOf(id), JobState.done);
  });

  test('the member of a periodic job reads the job the queue added', () async {
    // Arrange
    await FiberServices.startForTest();

    // Act
    await Jobs.idle;

    // Assert
    expect(
      const PeriodicJob<DailyBackup>.internal(JobKey('daily_backup')).info.value?.interval,
      const Duration(days: 1),
    );
  });

  test('a job reads the device that a test set', () async {
    // Arrange
    await FiberServices.startForTest();
    await Jobs.idle;
    Daemon.instance.debugOverride(_device(isOnline: false));

    // Act
    final offline = await Jobs.enqueue(task: const BackupWhenOnline());
    await Jobs.idle;
    Daemon.instance.debugOverride(_device(isOnline: true));
    final online = await Jobs.enqueue(task: const BackupWhenOnline());
    await Jobs.idle;

    // Assert
    expect(_stateOf(offline), JobState.failed);
    expect(Jobs.byId(offline).value?.error?.message, 'offline');
    expect(_stateOf(online), JobState.done);
    expect(Services.backup.count, 2);
  });

  test('the generated lookup refuses a type no job reads', () {
    // Act
    void read() => FiberServices.jobService(String);

    // Assert
    expect(read, throwsArgumentError);
  });
}
