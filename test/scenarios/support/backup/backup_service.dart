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

import 'package:fiber_services/fiber_services.dart';

part '../../../gen/analytika/scenarios/support/backup/backup_service.g.dart';
part '../../../gen/jobs/scenarios/support/backup/backup_service.g.dart';

/// A backup that counts its runs, which the jobs of its file read.
abstract interface class BackupService {
  /// How many backups ran.
  int get count;

  /// Runs a backup.
  Future<void> backUp();

  /// Adds a report of the backups to the queue, and answers its job.
  Future<JobId> report();
}

/// The events the analytics record about the backups.
@Analytics(tag: 'backup')
abstract final class BackupAnalytics {
  /// The backups so far were reported, [backups] of them.
  @Track()
  void reported({required int backups});

  /// A backup could not run, [retries] times in a row.
  @Track()
  void failed({required int retries});
}

/// The backup the app creates.
@Service()
final class BackupServiceImpl extends ServiceImpl implements BackupService {
  @override
  int count = 0;

  @override
  Future<void> backUp() async => count++;

  @override
  Future<JobId> report() => jobs.scenarios.support.backup.reportBackup.add(task: const ReportBackup());
}

/// The backup of each day, which the queue schedules on its own.
@Job(name: 'daily_backup')
final class DailyBackup extends JobTask {
  /// The task.
  const DailyBackup();

  @override
  Duration? get every => const Duration(days: 1);

  @override
  Future<JobOutcome> run(JobContext context) async {
    await context.service<BackupService>().backUp();
    return const JobOutcome.done();
  }
}

/// Reports the backups so far to the logs and to the analytics.
@Job(name: 'report_backup')
final class ReportBackup extends JobTask {
  /// The task.
  const ReportBackup();

  @override
  Future<JobOutcome> run(JobContext context) async {
    final backups = context.service<BackupService>().count;
    log.info(message: 'Backups so far: $backups.');
    analytika.backup.reported(backups: backups);
    return const JobOutcome.done();
  }
}

/// Runs a backup only while the device is online, as the device says.
@Job(name: 'backup_when_online')
final class BackupWhenOnline extends JobTask {
  /// The task.
  const BackupWhenOnline();

  @override
  Future<JobOutcome> run(JobContext context) async {
    final network = await daemon.network.read();
    if (network == null || !network.isOnline) return const JobOutcome.fail('offline');
    await context.service<BackupService>().backUp();
    return const JobOutcome.done();
  }
}
