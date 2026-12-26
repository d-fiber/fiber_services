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

/// Everything the services of a Fiber app use, in one import.
///
/// A services package depends on this package alone and imports this
/// library: the `@Service` classes and the preferences, the logs, the jobs,
/// the `@Json` models, the `@Env` constants read from a `.env` file, the
/// encrypted database and its rows, the local
/// analytics, the media the app keeps from the network (`NetworkMediaStore`,
/// to list, count and clear them), observables, the device, and `Parity` for
/// the value equality of the models. The device is read by the native code of this package,
/// which hands it to each service through the `daemon` getter of
/// `ServiceImpl`, with the types a service needs to read it.
/// `dart run fiber_services:build` writes
/// `lib/gen/services.g.dart`, with `FiberServices` and `Services`, and the
/// tests import `package:fiber_services/testing.dart`.
///
/// Once `main` awaited the two lines below, every service logs and tracks
/// with its `log` and `analytika` getters, with nothing to set up:
///
/// ```dart
/// import 'package:my_app/gen/services.g.dart';
///
/// Future<void> main() async {
///   await FiberServices.initialize();
///   await runApp(App(router: router(), title: () => S.common.name, theme: const Theme(), strings: S.delegate));
/// }
///
/// // In a service.
/// log.info(message: 'Cart synced.', tag: AppTags.sync);
/// analytika.cart.synced(items: 3);
/// ```
///
/// Every call of a service is timed on its own and every crash is kept,
/// each with the device of the moment, on the device and 30 days at most:
/// `Chrono` and `Blackbox` read and delete them.
///
/// ```dart
/// final slowest = Chrono.instance.slowest(10).value;
/// final fatal = Blackbox.instance.fatal.count.value;
/// ```
///
/// A file can import this library and the entry library of fiber_app for
/// its family of apps, `package:fiber_app/mobile.dart`,
/// `package:fiber_app/desktop.dart` or `package:fiber_app/web.dart`,
/// together: the types they both export, such as `Observable`, are the
/// same.
library;

export 'package:fiber_database/fiber_database.dart';
export 'package:fiber_env/fiber_env.dart';
export 'package:fiber_json/fiber_json.dart';
export 'package:fiber_log/fiber_log.dart';
export 'package:fiber_observable/fiber_observable.dart';
export 'package:fiber_parity/fiber_parity.dart';
export 'package:fiber_services/src/device/daemon.dart';
export 'package:fiber_services/src/device/follow/daemon_event.dart';
export 'package:fiber_services/src/device/follow/daemon_part.dart';
export 'package:fiber_services/src/device/follow/daemon_subscription.dart';
export 'package:fiber_services/src/device/follow/network_part.dart';
export 'package:fiber_services/src/device/model/daemon_topic.dart';
export 'package:fiber_services/src/device/model/device_state.dart';
export 'package:fiber_services/src/device/model/identity/app_info.dart';
export 'package:fiber_services/src/device/model/identity/device_hardware.dart';
export 'package:fiber_services/src/device/model/interaction/device_audio.dart';
export 'package:fiber_services/src/device/model/interaction/device_peripherals.dart';
export 'package:fiber_services/src/device/model/interaction/device_window.dart';
export 'package:fiber_services/src/device/model/network/device_network.dart';
export 'package:fiber_services/src/device/model/network/effective_connection_type.dart';
export 'package:fiber_services/src/device/model/network/network_kind.dart';
export 'package:fiber_services/src/device/model/network/network_quality.dart';
export 'package:fiber_services/src/device/model/network/network_reachability.dart';
export 'package:fiber_services/src/device/model/network/network_transport.dart';
export 'package:fiber_services/src/device/model/network/requests/request_failure.dart';
export 'package:fiber_services/src/device/model/network/requests/request_outcome.dart';
export 'package:fiber_services/src/device/model/network/requests/request_timer.dart';
export 'package:fiber_services/src/device/model/power/battery_state.dart';
export 'package:fiber_services/src/device/model/power/device_battery.dart';
export 'package:fiber_services/src/device/model/power/thermal_state.dart';
export 'package:fiber_services/src/device/model/resources/cpu_architecture.dart';
export 'package:fiber_services/src/device/model/resources/device_cpu.dart';
export 'package:fiber_services/src/device/model/resources/device_memory.dart';
export 'package:fiber_services/src/device/model/resources/device_storage.dart';
export 'package:fiber_services/src/device/model/resources/memory_pressure.dart';
export 'package:fiber_services/src/device/model/settings/device_access.dart';
export 'package:fiber_services/src/device/model/settings/device_accessibility.dart';
export 'package:fiber_services/src/device/model/settings/device_region.dart';
export 'package:fiber_services/src/device/model/settings/measurement_system.dart';
export 'package:fiber_services/src/events/definition/event.dart';
export 'package:fiber_services/src/events/definition/event_name.dart';
export 'package:fiber_services/src/events/event_stream.dart';
export 'package:fiber_services/src/events/events_writer.dart';
export 'package:fiber_services/src/jobs/access/jobs.dart';
export 'package:fiber_services/src/jobs/access/reading/job_group.dart';
export 'package:fiber_services/src/jobs/access/reading/jobs_observable.dart';
export 'package:fiber_services/src/jobs/access/writing/job_queue.dart';
export 'package:fiber_services/src/jobs/access/writing/jobs_writer.dart';
export 'package:fiber_services/src/jobs/access/writing/periodic_job.dart';
export 'package:fiber_services/src/jobs/definition/job.dart';
export 'package:fiber_services/src/jobs/definition/options/job_workers.dart';
export 'package:fiber_services/src/jobs/definition/options/jobs_options.dart';
export 'package:fiber_services/src/jobs/definition/options/retry_policy.dart';
export 'package:fiber_services/src/jobs/definition/registry/job_params.dart';
export 'package:fiber_services/src/jobs/definition/registry/job_registry.dart';
export 'package:fiber_services/src/jobs/definition/registry/job_type.dart';
export 'package:fiber_services/src/jobs/definition/requirements/job_requirement_at_key.dart';
export 'package:fiber_services/src/jobs/definition/requirements/job_requirements.dart';
export 'package:fiber_services/src/jobs/definition/task/job_context.dart';
export 'package:fiber_services/src/jobs/definition/task/job_outcome.dart';
export 'package:fiber_services/src/jobs/definition/task/job_task.dart';
export 'package:fiber_services/src/jobs/model/attempt/job_attempt.dart';
export 'package:fiber_services/src/jobs/model/attempt/job_attempt_result.dart';
export 'package:fiber_services/src/jobs/model/attempt/job_error.dart';
export 'package:fiber_services/src/jobs/model/attempt/job_error_kind.dart';
export 'package:fiber_services/src/jobs/model/errors/jobs_error_code.dart';
export 'package:fiber_services/src/jobs/model/errors/jobs_exception.dart';
export 'package:fiber_services/src/jobs/model/identity/job_id.dart';
export 'package:fiber_services/src/jobs/model/identity/job_key.dart';
export 'package:fiber_services/src/jobs/model/identity/job_name.dart';
export 'package:fiber_services/src/jobs/model/job/job_info.dart';
export 'package:fiber_services/src/jobs/model/job/job_priority.dart';
export 'package:fiber_services/src/jobs/model/job/job_requirement.dart';
export 'package:fiber_services/src/jobs/model/job/job_state.dart';
export 'package:fiber_services/src/permissions/models/bluetooth_use.dart';
export 'package:fiber_services/src/permissions/models/calendar_access.dart';
export 'package:fiber_services/src/permissions/models/location_precision.dart';
export 'package:fiber_services/src/permissions/models/location_use.dart';
export 'package:fiber_services/src/permissions/models/notifications_access.dart';
export 'package:fiber_services/src/permissions/models/permission_kind.dart';
export 'package:fiber_services/src/permissions/models/permission_setup_error.dart';
export 'package:fiber_services/src/permissions/models/permission_status.dart';
export 'package:fiber_services/src/permissions/parts/bluetooth_permission.dart';
export 'package:fiber_services/src/permissions/parts/calendar_permission.dart';
export 'package:fiber_services/src/permissions/parts/location_permission.dart';
export 'package:fiber_services/src/permissions/parts/notifications_permission.dart';
export 'package:fiber_services/src/permissions/parts/permission_part.dart' show BasicPermission, PermissionPart;
export 'package:fiber_services/src/permissions/parts/selectable_permission.dart' show SelectablePermission;
export 'package:fiber_services/src/permissions/permissions.dart';
export 'package:fiber_services/src/permissions/platform/permission_request.dart';
export 'package:fiber_services/src/preferences/codecs/preference_codec.dart';
export 'package:fiber_services/src/preferences/codecs/preference_json.dart';
export 'package:fiber_services/src/preferences/encryption/preference_encryption_issue.dart';
export 'package:fiber_services/src/preferences/errors/preference_setup_error.dart';
export 'package:fiber_services/src/preferences/key/keyed_preference.dart';
export 'package:fiber_services/src/preferences/key/preference_key.dart';
export 'package:fiber_services/src/preferences/preference/boolean/preference_boolean.dart';
export 'package:fiber_services/src/preferences/preference/boolean/preference_boolean_or_null.dart';
export 'package:fiber_services/src/preferences/preference/enumeration/preference_enumeration.dart';
export 'package:fiber_services/src/preferences/preference/enumeration/preference_enumeration_or_null.dart';
export 'package:fiber_services/src/preferences/preference/numbers/preference_double.dart';
export 'package:fiber_services/src/preferences/preference/numbers/preference_double_or_null.dart';
export 'package:fiber_services/src/preferences/preference/numbers/preference_int.dart';
export 'package:fiber_services/src/preferences/preference/numbers/preference_int_or_null.dart';
export 'package:fiber_services/src/preferences/preference/object/preference_object.dart';
export 'package:fiber_services/src/preferences/preference/object/preference_object_or_null.dart';
export 'package:fiber_services/src/preferences/preference/preference.dart';
export 'package:fiber_services/src/preferences/preference/preference_nullable.dart';
export 'package:fiber_services/src/preferences/preference/text/preference_string.dart';
export 'package:fiber_services/src/preferences/preference/text/preference_string_list.dart';
export 'package:fiber_services/src/preferences/preference/text/preference_string_list_or_null.dart';
export 'package:fiber_services/src/preferences/preference/text/preference_string_or_null.dart';
export 'package:fiber_services/src/preferences/preference/time/preference_date_time.dart';
export 'package:fiber_services/src/preferences/preference/time/preference_date_time_or_null.dart';
export 'package:fiber_services/src/preferences/preference/time/preference_duration.dart';
export 'package:fiber_services/src/preferences/preference/time/preference_duration_or_null.dart';
export 'package:fiber_services/src/preferences/preferences.dart';
export 'package:fiber_services/src/preferences/storage/memory_preferences_storage.dart';
export 'package:fiber_services/src/preferences/storage/preferences_storage.dart';
export 'package:fiber_services/src/preferences/store/preferences_store.dart';
export 'package:fiber_services/src/service/errors/service_setup_error.dart';
export 'package:fiber_services/src/service/initialize.dart';
export 'package:fiber_services/src/service/service.dart';
export 'package:fiber_services/src/service/service_impl.dart' hide disposeService, initializeService;
export 'package:fiber_services_analytika/fiber_services_analytika.dart';
export 'package:fiber_services_blackbox/fiber_services_blackbox.dart';
export 'package:fiber_services_chrono/fiber_services_chrono.dart';
export 'package:fiber_services_network_media/fiber_services_network_media.dart';
export 'package:sqlite3/common.dart'
    show CommonDatabase, CommonPreparedStatement, ResultSet, SqliteException, SqliteUpdate, SqliteUpdateKind;
