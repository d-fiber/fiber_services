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
/// - `FiberServices.startForTest`, generated in each services package, starts
///   the real services in memory in one line through `FiberServicesTestBed`
///   call, and releases them at the end of the test.
/// - `openInMemoryDatabase`, `MemoryPreferencesStorage`, `MemoryKeyStore`,
///   `LogDeviceSource.none()` and `AnalytikaDeviceSource.none()`, for a
///   test that calls `FiberServices.initialize` itself.
/// - `Logan`, for a test of the app that checks what its views logged, and
///   `Logan.logs.messagesOfCurrentRun`, the messages of the test in order.
/// - `Analytika` and the values it records, for a test of the app that
///   checks what `AnalytikaApp` recorded: the app gets only `AnalytikaApp`
///   from `fiber_app`, and `Analytika.events.namesOfCurrentSession`, the
///   events of the test in order.
/// - `sent` on each event of an `@Analytics` group, the values a service
///   sent it with during the test, oldest first:
///   `Services.analytika.payment.succeeded.sent`.
/// - `Daemon` and the values `Daemon.instance.debugOverride` takes
///   (`DeviceState`, `DeviceNetwork`, `DeviceBattery`...), for a test of the
///   app that plays an offline phone: the app has no access to the device
///   otherwise. `Daemon.instance.debugNetwork` with `DeviceNetwork.testWifi`,
///   `testCellular` or `testCaptive` sets the network alone.
/// - The fakes of `lib/gen/fakes.g.dart`, generated next to `Services`: one
///   per contract, such as
///   `FakeCounterService(count: const Observable.constant(3), increment: ...)`,
///   which takes only the members the test uses and throws a
///   `FakeMemberMissingError` naming any other.
/// - `FakeEvents`, generated next to the fakes, and its `FakeEventStream`
///   for each event: `send` plays the service that sends it, `record`
///   lists what the services sent.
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
///     final bed = await FiberServices.startForTest();
///
///     expect(Services.cart.cart.launches, 1);
///     expect(bed.database.select('SELECT 1'), hasLength(1));
///   });
/// }
/// ```
library;

export 'package:fiber_database/fiber_database.dart' show MemoryKeyStore;
export 'package:fiber_log/fiber_log.dart' show Logan, LogDeviceSource;
export 'package:fiber_services/src/device/daemon.dart' show Daemon;
export 'package:fiber_services/src/device/model/device_state.dart' show DeviceState;
export 'package:fiber_services/src/device/model/identity/app_info.dart' show AppInfo;
export 'package:fiber_services/src/device/model/identity/device_hardware.dart' show DeviceHardware;
export 'package:fiber_services/src/device/model/network/device_network.dart' show DeviceNetwork;
export 'package:fiber_services/src/device/model/network/network_kind.dart' show NetworkKind;
export 'package:fiber_services/src/device/model/power/battery_state.dart' show BatteryState;
export 'package:fiber_services/src/device/model/power/device_battery.dart' show DeviceBattery;
export 'package:fiber_services/src/preferences/storage/memory_preferences_storage.dart' show MemoryPreferencesStorage;
export 'package:fiber_services/src/testing/events/event_book_testing.dart';
export 'package:fiber_services/src/testing/events/fake_event_stream.dart';
export 'package:fiber_services/src/testing/fiber_services_initialize.dart';
export 'package:fiber_services/src/testing/fiber_services_test_bed.dart';
export 'package:fiber_services/src/testing/jobs/fake_job_requirements.dart';
export 'package:fiber_services/src/testing/jobs/jobs_test_clock.dart';
export 'package:fiber_services/src/testing/jobs/start_jobs_for_test.dart';
export 'package:fiber_services/src/testing/logs/log_book_testing.dart';
export 'package:fiber_services/src/testing/permissions/fake_permission.dart';
export 'package:fiber_services/src/testing/permissions/fake_permissions.dart';
export 'package:fiber_services/src/testing/support/fake_member_missing_error.dart';
export 'package:fiber_services/src/testing/support/in_memory_database.dart';
export 'package:fiber_services_analytika/fiber_services_analytika.dart';
export 'package:fiber_services_analytika/testing.dart' show AnalytikaTrackTestingExtension;
export 'package:flutter_test/flutter_test.dart';
