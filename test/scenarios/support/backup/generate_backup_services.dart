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

import 'package:fiber_services/src/tooling/generators/analytika/reading/analytics_group_declaration.dart';
import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/services_writer.dart';

/// The library of the service and of its job, imported by the generated
/// file next to it.
const String _backup = 'backup_service.dart';

/// The generated file of the backup scenarios, relative to the package.
const String backupServicesPath = 'test/scenarios/support/backup/backup_services.g.dart';

/// The generated file of the backup scenarios, as the builder writes it
/// now from the service and the job of `backup_service.dart`.
String writeBackupServices() => writeServices(
  services: const [
    ServiceSpec(
      className: 'BackupServiceImpl',
      libraryUri: _backup,
      typeName: 'BackupService',
      typeLibraryUri: _backup,
      references: [
        TypeReference(name: 'BackupService', libraryUri: _backup),
        TypeReference(name: 'BackupServiceImpl', libraryUri: _backup),
      ],
      name: 'backup',
      folders: [],
      isLazy: false,
      dependencies: [],
      isInitializeDeclared: false,
    ),
  ],
  analytics: const [
    AnalyticsGroupDeclaration(
      className: 'BackupAnalytics',
      tag: 'backup',
      getter: 'backup',
      eventNames: ['backup_reported'],
      path: _backup,
    ),
  ],
  jobs: const [
    JobEntry(name: 'daily_backup', className: 'DailyBackup', libraryUri: _backup),
    JobEntry(name: 'report_backup', className: 'ReportBackup', libraryUri: _backup),
    JobEntry(name: 'backup_when_online', className: 'BackupWhenOnline', libraryUri: _backup),
  ],
);

/// Writes `backup_services.g.dart` again after a change of the builder:
/// `dart run test/scenarios/support/backup/generate_backup_services.dart`.
void main() => File(backupServicesPath).writeAsStringSync(writeBackupServices());
