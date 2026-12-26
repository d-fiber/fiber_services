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

import 'package:fiber_services/src/tooling/generators/services/models/type_reference.dart';

/// The source of the generated `FiberServices`, written after the
/// facades: what `main` awaits before `runApp`, which hands
/// `FiberServices.jobRegistry`, [registry] the const expression of the
/// registry of the jobs, to the queue of the jobs, after it registers the
/// codec of each of [models], the models of the object preferences,
/// imported behind their prefix. [jobServices] is the body of
/// `FiberServices.jobService`, through which the tasks read the service of
/// their file. With [backgroundLibrary], the library of the file written,
/// the system runs the background jobs through the `fiberBackgroundJobs`
/// written after it.
String fiberServicesSource({
  required String registry,
  required Map<TypeReference, String> models,
  required String jobServices,
  String? backgroundLibrary,
  List<String> permissions = const [],
}) =>
    '''
/// Starts everything the app needs before its first frame: the logs, the
/// preferences, the jobs and every service.
///
/// `main` awaits it first, before `runApp`. It makes sure the binding of
/// Flutter exists, which the plugins of the services need. Once it
/// completes, `Logan`, `Jobs`, every preference and every getter of
/// `Services` can be read from anywhere, and `Analytika` too when a
/// service called `Analytika.initialize()` in its `initialize()`.
///
/// ```dart
/// Future<void> main() async {
///   await FiberServices.initialize();
///   await runApp(App(router: router(), title: () => S.common.name, theme: const Theme(), strings: S.delegate));
/// }
/// ```
abstract final class FiberServices {
  /// Every `@Job` task of the package, which [initialize] hands to the
  /// queue of the jobs.
  ///
  /// A test that starts the queue alone gives it to `startJobsForTest`:
  ///
  /// ```dart
  /// setUp(() => startJobsForTest(registry: FiberServices.jobRegistry));
  /// ```
  static const JobRegistry jobRegistry = $registry;

  /// The service a job reads with `context.service`, read as [type]: the
  /// one of the file of the job, the same object the app uses, or the fake
  /// a test registered with `Services.register`.
  ///
  /// [initialize] hands it to the queue of the jobs. A test that starts the
  /// queue alone gives it to `startJobsForTest`, so that a job reads the
  /// fake:
  ///
  /// ```dart
  /// Services.register<BackupService>(service: FakeBackupService());
  /// await startJobsForTest(registry: FiberServices.jobRegistry, services: FiberServices.jobService);
  /// ```
  ///
  /// Throws an [ArgumentError] for a type no job reads.
  static Object jobService(Type type) {
$jobServices  }

  /// Starts the logs, the preferences and the jobs, then creates the
  /// services.
  ///
  /// Every preference is loaded before the first `initialize()` of a service, and
  /// a service can enqueue jobs from its `initialize()`: they run once every
  /// service is created. What is logged or captured before the start
  /// completes is not lost.
  ///
  /// The analytics start with the line `await Analytika.initialize();` in
  /// the `initialize()` of a service, which reads the device given here: they
  /// record from then on, and removing that line turns them off.
  ///
  /// [log] and [jobs] set how the logs and the jobs behave, [chrono] how
  /// the timings of the service calls are kept, and [blackbox] how the
  /// crashes are kept: each 30 days at most.
  ///
  /// Calling it again gives the same future. When it throws, what it started
  /// is stopped and a later call tries again. It throws the
  /// `DatabaseSetupError` of the database, the `LogException`, the
  /// `AnalytikaException`, the `JobsException`, the `ChronoException` or the
  /// `BlackboxException` of the part that failed.
  ///
  /// A test replaces the stored data and the device with [database], [keys],
  /// [preferences], [logDevice] and [analytikaDevice]:
  ///
  /// ```dart
  /// await FiberServices.initialize(
  ///   log: const LogOptions(isPrintingToConsole: false),
  ///   database: inMemoryDatabase(),
  ///   logDevice: const LogDeviceSource.none(),
  ///   analytikaDevice: const AnalytikaDeviceSource.none(),
  /// );
  /// addTearDown(FiberServices.reset);
  /// ```
  ///
  /// [startForTest] does all of it in one line.
  static Future<void> initialize({
    LogOptions log = const LogOptions(),
    JobsOptions jobs = const JobsOptions(),
    ChronoOptions chrono = const ChronoOptions(),
    BlackboxOptions blackbox = const BlackboxOptions(),
    @visibleForTesting CommonDatabase? database,
    @visibleForTesting DatabaseKeyStore keys = const DatabaseKeyStore.secure(),
    @visibleForTesting LogDeviceSource? logDevice,
    @visibleForTesting AnalytikaDeviceSource? analytikaDevice,
    @visibleForTesting PreferencesStorage? preferences,
  }) ${_registeringModels(models)}ServicesStartup.initialize(
    createServices: Services.initialize,
    resetServices: Services.reset,
    log: log,
    jobs: jobs,
    chrono: chrono,
    blackbox: blackbox,
    jobRegistry: jobRegistry,
    jobServices: jobService,${backgroundLibrary == null ? '' : "\n    backgroundJobsLibrary: '$backgroundLibrary',"}
    database: database,
    keys: keys,
    logDevice: logDevice,
    analytikaDevice: analytikaDevice,
    preferences: preferences,${_permissionsArgument(permissions)}
  );${models.isEmpty ? '' : '\n  }'}

  /// Whether the app is started, now and as it changes: `false` before
  /// [initialize] completes, after a failed one and after [reset].
  ///
  /// ```dart
  /// FiberServices.isInitialized.value;               // false
  /// await FiberServices.initialize();
  /// FiberServices.isInitialized.value;               // true
  /// FiberServices.isInitialized.stream.listen(show); // true, then false
  /// ```
  static Observable<bool> get isInitialized => ServicesStartup.isInitialized;

  /// Puts everything [initialize] started back as before it, so that the
  /// next test starts from scratch.
  ///
  /// The jobs stop first, then the services are forgotten, without anything
  /// called on them, then the logs, the preferences and the analytics stop.
  /// What the device reported is forgotten and the database closes, even
  /// when a service still holds its tables. A timer or a socket a service
  /// opened stays open: a test replaces such a service with a fake. Does
  /// nothing before [initialize].
  @visibleForTesting
  static Future<void> reset() =>
      ServicesStartup.reset(Services.reset);

  /// Starts every service in memory for the current test, and [reset]s them
  /// when it ends: the one way to start them in a test.
  ///
  /// The database, the keys and the preferences live in memory, the device
  /// reports nothing and the logs are not printed. Give [preferences] to
  /// start with stored values, and [log] and [jobs] to change the options.
  /// The bed it gives reads what the services wrote in its `database`.
  ///
  /// ```dart
  /// test('the cart counts the launches', () async {
  ///   await FiberServices.startForTest();
  ///
  ///   expect(Services.cart.cart.launches, 1);
  /// });
  /// ```
  ///
  /// In a widget test, give [tester]: the start and the reset then run in
  /// `tester.runAsync`, in real time, which the database and the jobs need.
  ///
  /// ```dart
  /// testWidgets('the cart shows its launches', (tester) async {
  ///   await FiberServices.startForTest(tester: tester);
  ///   await tester.pumpWidget(const CartView());
  /// });
  /// ```
  ///
  /// It brings `flutter_test` into the imports of this file, at no cost to
  /// the app: nothing the app runs calls it, so tree shaking leaves it and
  /// `flutter_test` out of the built app.
  @visibleForTesting
  static Future<FiberServicesTestBed> startForTest({
    WidgetTester? tester,
    MemoryPreferencesStorage? preferences,
    LogOptions log = const LogOptions(isPrintingToConsole: false),
    JobsOptions jobs = const JobsOptions(),
  }) => FiberServicesTestBed.start(
    initialize: (bed) => initialize(
      log: bed.log,
      jobs: bed.jobs,
      database: bed.database,
      keys: bed.keys,
      logDevice: bed.logDevice,
      analytikaDevice: bed.analytikaDevice,
      preferences: bed.preferences,
    ),
    reset: reset,
    tester: tester,
    preferences: preferences,
    log: log,
    jobs: jobs,
  );
}
${backgroundLibrary == null ? '' : _backgroundEntry}''';

/// The function the system runs for the background jobs, in an engine of
/// its own, when the app is in the background or closed.
const String _backgroundEntry = '''
/// Runs the background jobs of [FiberServices.jobRegistry] when the system
/// wakes the app for them, without a screen: the plugin starts this
/// function in an engine of its own. Nothing calls it from the app.
@pragma('vm:entry-point')
Future<void> fiberBackgroundJobs() => runBackgroundJobs(FiberServices.jobRegistry);
''';

/// The start of the body of `FiberServices.initialize()`: an arrow without
/// [models], and otherwise a block that registers the codec of each model
/// before it returns the start.
String _registeringModels(Map<TypeReference, String> models) {
  if (models.isEmpty) return '=> ';
  final registrations = StringBuffer();
  for (final MapEntry(key: model, value: prefix) in models.entries) {
    registrations
      ..write('    registerPreferenceObjectCodec<$prefix.${model.name}>(\n')
      ..write('      toJson: (value) => value.toJson(),\n')
      ..write('      fromJson: $prefix.${model.name}.fromJson,\n')
      ..write('    );\n');
  }
  return '{\n$registrations    return ';
}

String _permissionsArgument(List<String> permissions) => permissions.isEmpty
    ? ''
    : '\n    permissions: const [${permissions.map((kind) => 'PermissionKind.$kind').toList().join(', ')}],';
