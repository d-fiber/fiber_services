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
/// analytics, money, measures, observables, the device, and `Parity` for the
/// value equality of the models. The device comes from service_core, which
/// hands it to each service through the `daemon` getter of `ServiceImpl`,
/// with the types a service needs to read it. `dart run fiber_services:build` writes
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
///   await FiberApp.initialize();
///   runApp(const App());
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
export 'package:fiber_jobs/jobs.dart';
export 'package:fiber_json/json.dart';
export 'package:fiber_logan/logan.dart';
export 'package:fiber_measure/measure.dart';
export 'package:fiber_money/money.dart';
export 'package:fiber_observable/observable.dart';
export 'package:fiber_parity/parity.dart';
export 'package:fiber_service_core/service_core.dart';
export 'package:sqlite3/common.dart'
    show
        CommonDatabase,
        CommonPreparedStatement,
        ResultSet,
        SqliteException,
        SqliteUpdate,
        SqliteUpdateKind;
