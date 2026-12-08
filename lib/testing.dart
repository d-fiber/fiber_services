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

/// Everything a test of a services package needs, `flutter_test` included,
/// so the package lists no other test dependency.
///
/// A test imports it next to `package:fiber_services/fiber_services.dart`:
///
/// - `FiberServicesTestBed.start` starts the real services in memory in one
///   call, and releases them at the end of the test.
/// - `openInMemoryDatabase`, `MemoryPreferencesStorage`, `MemoryKeyStore`,
///   `LoganDeviceSource.none()` and `AnalytikaDeviceSource.none()`, for a
///   test that calls `FiberServices.initialize` itself.
/// - `Logan`, for a test of the app that checks what its views logged.
/// - `Analytika` and the values it records, for a test of the app that
///   checks what the capture recorded or sets the consent: the app gets
///   only the capture from `fiber_app`.
/// - `Daemon` and the values `Daemon.instance.debugOverride` takes
///   (`DeviceState`, `DeviceNetwork`, `DeviceBattery`...), for a test of the
///   app that plays an offline phone: the app has no access to the device
///   otherwise.
/// - `startJobsForTest`, `JobsTestClock` and `FakeJobRequirements`, for a
///   test of the job queue: a queue that keeps nothing between tests, a
///   clock moved by hand, and requirements turned on and off.
///
/// ```dart
/// import 'package:fiber_services/fiber_services.dart';
/// import 'package:fiber_services/testing.dart';
/// import 'package:services/gen/services.g.dart';
///
/// void main() {
///   test('the cart counts the launches', () async {
///     final bed = await FiberServicesTestBed.start(
///       initialize: FiberServices.initialize,
///       dispose: FiberServices.dispose,
///     );
///
///     expect(Services.cart.cart.launches, 1);
///     expect(bed.database.select('SELECT 1'), hasLength(1));
///   });
/// }
/// ```
library;

export 'package:fiber_analytika/analytika.dart';
export 'package:fiber_database/database.dart' show MemoryKeyStore;
export 'package:fiber_logan/logan.dart' show Logan, LoganDeviceSource;
export 'package:fiber_services/src/core/daemon/daemon.dart' show Daemon;
export 'package:fiber_services/src/core/daemon/model/device_state.dart'
    show DeviceState;
export 'package:fiber_services/src/core/daemon/model/identity/app_info.dart'
    show AppInfo;
export 'package:fiber_services/src/core/daemon/model/identity/device_hardware.dart'
    show DeviceHardware;
export 'package:fiber_services/src/core/daemon/model/network/device_network.dart'
    show DeviceNetwork;
export 'package:fiber_services/src/core/daemon/model/network/network_kind.dart'
    show NetworkKind;
export 'package:fiber_services/src/core/daemon/model/power/battery_state.dart'
    show BatteryState;
export 'package:fiber_services/src/core/daemon/model/power/device_battery.dart'
    show DeviceBattery;
export 'package:fiber_services/src/core/jobs/testing/fake_job_requirements.dart';
export 'package:fiber_services/src/core/jobs/testing/jobs_test_clock.dart';
export 'package:fiber_services/src/core/jobs/testing/start_jobs_for_test.dart';
export 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart'
    show MemoryPreferencesStorage;
export 'package:fiber_services/src/testing/fiber_services_initialize.dart';
export 'package:fiber_services/src/testing/fiber_services_test_bed.dart';
export 'package:fiber_services/src/testing/in_memory_database.dart';
export 'package:flutter_test/flutter_test.dart';
