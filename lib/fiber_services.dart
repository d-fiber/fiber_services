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
/// the `@Json` models, the encrypted database and its rows, the local
/// analytics, observables, the device, and `Parity` for the value equality
/// of the models. The device is read by the native code of this package,
/// which hands it to each service through the `daemon` getter of
/// `ServiceImpl`, with the types a service needs to read it.
/// `dart run fiber_services:build` writes
/// `lib/gen/services.g.dart`, with `FiberServices` and `Services`, and the
/// tests import `package:fiber_services/testing.dart`.
///
/// Once `main` awaited the two lines below, every service logs and tracks
/// with its `logan` and `analytika` getters, with nothing to set up:
///
/// ```dart
/// import 'package:my_app/gen/services.g.dart';
///
/// Future<void> main() async {
///   await FiberServices.initialize();
///   await runApp(app());
/// }
///
/// // In a service.
/// logan.info(message: 'Cart synced.', tag: AppTags.sync);
/// analytika.track(const CartSynced(items: 3));
/// ```
///
/// A file can import this library and `package:fiber_app/fiber_app.dart`
/// together: the types they both export, such as `Observable`, are the
/// same.
library;

export 'package:fiber_analytika/analytika.dart';
export 'package:fiber_database/database.dart';
export 'package:fiber_json/json.dart';
export 'package:fiber_logan/logan.dart';
export 'package:fiber_observable/observable.dart';
export 'package:fiber_parity/parity.dart';
export 'package:fiber_services/src/core/annotation/service.dart';
export 'package:fiber_services/src/core/daemon/daemon.dart';
export 'package:fiber_services/src/core/daemon/follow/daemon_event.dart';
export 'package:fiber_services/src/core/daemon/follow/daemon_part.dart';
export 'package:fiber_services/src/core/daemon/follow/daemon_subscription.dart';
export 'package:fiber_services/src/core/daemon/follow/network_part.dart';
export 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
export 'package:fiber_services/src/core/daemon/model/device_state.dart';
export 'package:fiber_services/src/core/daemon/model/identity/app_info.dart';
export 'package:fiber_services/src/core/daemon/model/identity/device_hardware.dart';
export 'package:fiber_services/src/core/daemon/model/interaction/device_audio.dart';
export 'package:fiber_services/src/core/daemon/model/interaction/device_peripherals.dart';
export 'package:fiber_services/src/core/daemon/model/interaction/device_window.dart';
export 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
export 'package:fiber_services/src/core/daemon/model/network/effective_connection_type.dart';
export 'package:fiber_services/src/core/daemon/model/network/network_kind.dart';
export 'package:fiber_services/src/core/daemon/model/network/network_quality.dart';
export 'package:fiber_services/src/core/daemon/model/network/network_reachability.dart';
export 'package:fiber_services/src/core/daemon/model/network/network_transport.dart';
export 'package:fiber_services/src/core/daemon/model/network/request_failure.dart';
export 'package:fiber_services/src/core/daemon/model/network/request_outcome.dart';
export 'package:fiber_services/src/core/daemon/model/network/request_timer.dart';
export 'package:fiber_services/src/core/daemon/model/power/battery_state.dart';
export 'package:fiber_services/src/core/daemon/model/power/device_battery.dart';
export 'package:fiber_services/src/core/daemon/model/power/thermal_state.dart';
export 'package:fiber_services/src/core/daemon/model/resources/cpu_architecture.dart';
export 'package:fiber_services/src/core/daemon/model/resources/device_cpu.dart';
export 'package:fiber_services/src/core/daemon/model/resources/device_memory.dart';
export 'package:fiber_services/src/core/daemon/model/resources/device_storage.dart';
export 'package:fiber_services/src/core/daemon/model/resources/memory_pressure.dart';
export 'package:fiber_services/src/core/daemon/model/settings/device_access.dart';
export 'package:fiber_services/src/core/daemon/model/settings/device_accessibility.dart';
export 'package:fiber_services/src/core/daemon/model/settings/device_region.dart';
export 'package:fiber_services/src/core/daemon/model/settings/measurement_system.dart';
export 'package:fiber_services/src/core/jobs/annotation/job.dart';
export 'package:fiber_services/src/core/jobs/annotation/job_runner.dart';
export 'package:fiber_services/src/core/jobs/exception/jobs_error_code.dart';
export 'package:fiber_services/src/core/jobs/exception/jobs_exception.dart';
export 'package:fiber_services/src/core/jobs/jobs.dart';
export 'package:fiber_services/src/core/jobs/model/attempt/job_attempt.dart';
export 'package:fiber_services/src/core/jobs/model/attempt/job_attempt_result.dart';
export 'package:fiber_services/src/core/jobs/model/attempt/job_error.dart';
export 'package:fiber_services/src/core/jobs/model/attempt/job_error_kind.dart';
export 'package:fiber_services/src/core/jobs/model/identity/job_id.dart';
export 'package:fiber_services/src/core/jobs/model/identity/job_key.dart';
export 'package:fiber_services/src/core/jobs/model/identity/job_name.dart';
export 'package:fiber_services/src/core/jobs/model/job/job_info.dart';
export 'package:fiber_services/src/core/jobs/model/job/job_priority.dart';
export 'package:fiber_services/src/core/jobs/model/job/job_requirement.dart';
export 'package:fiber_services/src/core/jobs/model/job/job_state.dart';
export 'package:fiber_services/src/core/jobs/options/job_workers.dart';
export 'package:fiber_services/src/core/jobs/options/jobs_options.dart';
export 'package:fiber_services/src/core/jobs/options/retry_policy.dart';
export 'package:fiber_services/src/core/jobs/read/job_group.dart';
export 'package:fiber_services/src/core/jobs/read/jobs_observable.dart';
export 'package:fiber_services/src/core/jobs/registry/job_params.dart';
export 'package:fiber_services/src/core/jobs/registry/job_registry.dart';
export 'package:fiber_services/src/core/jobs/registry/job_type.dart';
export 'package:fiber_services/src/core/jobs/requirement/job_requirements.dart';
export 'package:fiber_services/src/core/jobs/task/job_context.dart';
export 'package:fiber_services/src/core/jobs/task/job_outcome.dart';
export 'package:fiber_services/src/core/jobs/task/job_task.dart';
export 'package:fiber_services/src/core/preferences/codecs/preference_codec.dart';
export 'package:fiber_services/src/core/preferences/codecs/preference_json.dart';
export 'package:fiber_services/src/core/preferences/encryption/preference_encryption_issue.dart';
export 'package:fiber_services/src/core/preferences/errors/preference_setup_error.dart';
export 'package:fiber_services/src/core/preferences/preference/keyed_preference.dart';
export 'package:fiber_services/src/core/preferences/preference/preference.dart';
export 'package:fiber_services/src/core/preferences/preference/preference_key.dart';
export 'package:fiber_services/src/core/preferences/preference/preference_nullable.dart';
export 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double.dart';
export 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_double_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int.dart';
export 'package:fiber_services/src/core/preferences/preference/types/numbers/preference_int_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/preference_boolean.dart';
export 'package:fiber_services/src/core/preferences/preference/types/preference_boolean_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration.dart';
export 'package:fiber_services/src/core/preferences/preference/types/preference_enumeration_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/preference_object.dart';
export 'package:fiber_services/src/core/preferences/preference/types/preference_object_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/text/preference_string.dart';
export 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list.dart';
export 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_list_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/text/preference_string_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time.dart';
export 'package:fiber_services/src/core/preferences/preference/types/time/preference_date_time_or_null.dart';
export 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration.dart';
export 'package:fiber_services/src/core/preferences/preference/types/time/preference_duration_or_null.dart';
export 'package:fiber_services/src/core/preferences/preferences.dart';
export 'package:fiber_services/src/core/preferences/storage/memory_preferences_storage.dart';
export 'package:fiber_services/src/core/preferences/storage/preferences_storage.dart';
export 'package:fiber_services/src/core/preferences/store/preferences_store.dart';
export 'package:fiber_services/src/core/scope/service_setup_error.dart';
export 'package:fiber_services/src/core/service/service_impl.dart';
export 'package:sqlite3/common.dart'
    show
        CommonDatabase,
        CommonPreparedStatement,
        ResultSet,
        SqliteException,
        SqliteUpdate,
        SqliteUpdateKind;
