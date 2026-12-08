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

/// The source of the generated `FiberServices`, written after the
/// facades: what `main` awaits before `runApp`, which hands
/// [registry], the expression of the registry of the jobs, to the queue of
/// the jobs.
String fiberServicesSource(String registry) =>
    '''
/// Starts everything the app needs before its first frame: the logs, the
/// analytics, the preferences, the jobs and every service.
///
/// `main` awaits it first, before `runApp`. It makes sure the binding of
/// Flutter exists, which the plugins of the services need. Once it
/// completes, `Logan`, `Analytika`, `Jobs`, every preference and every
/// getter of `Services` can be read from anywhere.
///
/// ```dart
/// Future<void> main() async {
///   await FiberServices.initialize();
///   await runApp(app());
/// }
/// ```
abstract final class FiberServices {
  /// Starts the logs, the analytics, the preferences and the jobs, then
  /// creates the services.
  ///
  /// Every preference is loaded before the first `init()` of a service, and
  /// a service can enqueue jobs from its `init()`: they run once every
  /// service is created. What is logged or captured before the start
  /// completes is not lost.
  ///
  /// [logan], [analytika] and [jobs] set how the logs, the analytics and the
  /// jobs behave. [analytikaSender] is what `Analytika.share.send()` sends
  /// the analytics with, to a server the app chooses; without it they stay on
  /// the device.
  ///
  /// Calling it again gives the same future. When it throws, what it started
  /// is released and a later call tries again. It throws the
  /// `DatabaseSetupError` of the database, the `LoganException`, the
  /// `AnalytikaException` or the `JobsException` of the part that failed.
  ///
  /// A test replaces the stored data and the device with [database], [keys],
  /// [preferences], [loganDevice] and [analytikaDevice]:
  ///
  /// ```dart
  /// await FiberServices.initialize(
  ///   logan: const LoganOptions(printToConsole: false),
  ///   database: sqlite3.openInMemory(),
  ///   loganDevice: const LoganDeviceSource.none(),
  ///   analytikaDevice: const AnalytikaDeviceSource.none(),
  /// );
  /// addTearDown(FiberServices.dispose);
  /// ```
  static Future<void> initialize({
    LoganOptions logan = const LoganOptions(),
    AnalytikaOptions analytika = const AnalytikaOptions(),
    JobsOptions jobs = const JobsOptions(),
    AnalytikaSender? analytikaSender,
    @visibleForTesting CommonDatabase? database,
    @visibleForTesting DatabaseKeyStore keys = const DatabaseKeyStore.secure(),
    @visibleForTesting LoganDeviceSource? loganDevice,
    @visibleForTesting AnalytikaDeviceSource? analytikaDevice,
    @visibleForTesting PreferencesStorage? preferences,
  }) => ServicesStartup.initialize(
    createServices: Services.initialize,
    disposeServices: Services.dispose,
    logan: logan,
    analytika: analytika,
    jobs: jobs,
    jobRegistry: $registry,
    analytikaSender: analytikaSender,
    database: database,
    keys: keys,
    loganDevice: loganDevice,
    analytikaDevice: analytikaDevice,
    preferences: preferences,
  );

  /// Whether the app is started, now and as it changes: `false` before
  /// [initialize] completes, after a failed one and after [dispose].
  ///
  /// ```dart
  /// FiberServices.isInitialized.value;               // false
  /// await FiberServices.initialize();
  /// FiberServices.isInitialized.value;               // true
  /// FiberServices.isInitialized.stream.listen(show); // true, then false
  /// ```
  static Observable<bool> get isInitialized => ServicesStartup.isInitialized;

  /// Stops everything [initialize] started, for a test or an app that
  /// closes.
  ///
  /// The jobs stop first, so that no task runs on a service being released.
  /// The services are released next, while they can still read their
  /// preferences, log and record. Does nothing before [initialize].
  static Future<void> dispose() =>
      ServicesStartup.dispose(Services.dispose);
}
''';
