# fiber_services

The services side of a Fiber app in one dependency: services created from your `@Service` classes, typed preferences, a persistent job queue, the device, and the commands and test doubles that go with them.

`fiber_services` is the only dependency of the services package of a Fiber project. The Flutter app never imports it: it depends on [fiber_app](../app/README.md) and reads your services through your services package. The jobs run only while the app is open, and on the web the database and the encrypted preferences are kept unencrypted.

|             | Android | iOS   | Linux | macOS  | Web | Windows |
|-------------|---------|-------|-------|--------|-----|---------|
| **Support** | SDK 24+ | 13.0+ | Any   | 10.15+ | Any | Any     |

## Usage

A service is an interface that the rest of the app reads, and a class marked `@Service()` that extends `ServiceImpl`:

```dart
// services/lib/src/stats/launch_counter_service.dart
import 'package:fiber_services/fiber_services.dart';

abstract interface class LaunchCounterService {
  int get count;
}

@Service()
final class LaunchCounterServiceImpl extends ServiceImpl
    implements LaunchCounterService {
  static final PreferenceInt _launches = PreferenceInt(key: 'launches', min: 0);

  late final int _count;

  @override
  int get count => _count;

  @override
  Future<void> init() async {
    await _launches.update((count) => count + 1);
    _count = _launches.value;
    log.info(message: 'Launch $_count.');
  }
}
```

`dart run fiber_services:build` writes `FiberServices` and `Services` into `services/lib/gen/services.g.dart`. The `main` of the app awaits one call before it shows anything. From then on, the app reads the service as `Services.stats.launchCounter`:

```dart
// app/lib/main.dart
import 'package:fiber_app/fiber_app.dart';
import 'package:services/gen/services.g.dart';

Future<void> main() async {
  await FiberServices.initialize();
  await runApp(app());
}
```

`app()` returns the `FiberApp` of your app, described in [fiber_app](../app/README.md). See the [example services package](../../example/services/lib) and the [example app](../../example/app/lib/main.dart) for a complete project, and the [plugin example](example/lib/main.dart) for the device, the jobs and the preferences on their own.

## Setup

A Fiber project has two packages: `services/`, a Dart package that holds your `@Service` classes and depends on `fiber_services` alone, and `app/`, the Flutter app, which depends on `fiber_app` and on `../services`.

### services/pubspec.yaml

This is the whole file: the build and test tools come through `fiber_services`.

```yaml
name: services
publish_to: none

environment:
  sdk: ">=3.13.0 <4.0.0"

dependencies:
  fiber_services:
    git:
      url: https://github.com/<organization>/caleb.git
      path: fiber/services
      ref: v1.0.0

hooks:
  user_defines:
    sqlite3:
      source: sqlite3mc
```

### app/pubspec.yaml

```yaml
dependencies:
  fiber_app:
    git:
      url: https://github.com/<organization>/caleb.git
      path: fiber/app
      ref: v1.0.0
  flutter:
    sdk: flutter
  services:
    path: ../services

hooks:
  user_defines:
    sqlite3:
      source: sqlite3mc
```

Give `fiber_app` and `fiber_services` the same `ref`: they share packages, and pub refuses one package from two refs.

The `hooks` block picks the encrypted build of SQLite. Dart reads it only from the package you run, so both pubspecs carry it. Without it in `app/`, `FiberServices.initialize()` throws a `DatabaseNotEncryptedError`; in `services/`, it makes the tests run on the same database as your users.

### Generating the code

Run the builders from `services/`, once or on each change:

```shell
dart run fiber_services:build
dart run fiber_services:watch
```

Extra arguments, such as `--verbose`, are passed on to build_runner. The services package lists neither `build_runner` nor `flutter_test`. The command writes, in the services package:

- `lib/gen/services.g.dart`, with `FiberServices` and `Services`;
- `lib/gen/jobs.g.dart`, the registry of your `@Job` tasks, when there is one;
- `lib/gen/database/tables.g.dart` and `lib/gen/database/schema.g.dart` for your `@Table` models. Commit the schema file: it is the history of your tables;
- the part of each file of `@Json` models, under `lib/gen/json/` in the same tree as `lib/`: `lib/src/task.dart` declares `part '../gen/json/src/task.g.dart';`;
- the part of each file of `@Env` classes, under `lib/gen/env/`, with the values of their `.env` file as typed constants. See [env](../../packages/core/env/README.md).

Export the generated file from the library of your services package, as [the example](../../example/services/lib/services.dart) does, so the app imports `package:services/services.dart` alone.

### Lints

The `analysis_options.yaml` of `services/` starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

It turns on the lint rules of the repository and the [fiber_services_lints](lints/README.md) analyzer plugin. After the first `pub get`, restart the analysis server once so it loads the plugin. `dart run fiber_services:fix` applies the quick fixes of these rules to the whole package, or to the files and folders you give it, and adds every `const` the code can take.

### Android

No configuration required. The plugin declares the `INTERNET` and `ACCESS_NETWORK_STATE` permissions, which merge into the manifest of your app.

### iOS

No configuration required.

### Linux

Install libsecret and run a keyring: the key of the database is kept there. Without them, `FiberServices.initialize()` throws a `DatabaseKeyUnavailableError`.

### macOS

A sandboxed app needs the `com.apple.security.network.client` entitlement in `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements`, otherwise the network part of the device cannot tell a working network from a captive one:

```xml
<key>com.apple.security.network.client</key>
<true/>
```

### Web

Serve `sqlite3.wasm` next to the `index.html` of the app, in its `web/` folder: the database loads it when it opens. See [database](../../packages/database/README.md) for the limits of the database in a browser.

### Windows

No configuration required.

## Writing services

A service can take other services in its constructor: the builder creates it after them, and runs the `init()` of services that do not need each other at the same time. The folder of the file gives the group of its getter, and the interface name without `Service` gives the getter, so `lib/src/stats/launch_counter_service.dart` is read as `Services.stats.launchCounter`.

`@Service()` takes `lazy`, `order`, `internal` and `name`. A mistake in the graph, such as a missing service or two services that need each other, stops the build with a message that says what to write.

See the [service guide](doc/service_core.md) for dependencies, the options, the folders and `dispose()`.

## Logging and recording analytics

Every service has a `log` getter, a `LogWriter`, and an `analytika` getter, an `AnalytikaWriter`, with nothing to inject:

```dart
log.info(message: 'Tasks synced.', data: {'count': changed.length});
analytika.track(TasksSynced(changed.length));
```

`TasksSynced` is an `AnalytikaEvent`: a class with a constant name and typed fields.

The app only records the analytics of its screens. A custom event, an error shown or a retry is recorded by a service. Nothing is recorded until one of your services starts the analytics in its `init()`:

```dart
@Service()
final class AnalyticsService extends ServiceImpl {
  @override
  Future<void> init() => Analytika.initialize();
}
```

`FiberServices.initialize()` gives the analytics the device, so the call needs no argument; it takes `retentionDays`, `sessionTimeout` and the `sender` of `Analytika.share.send()`. To turn the analytics off, for the GDPR or any other reason, remove that line: nothing is recorded, and the app runs the same. See [log](../../packages/core/log/README.md) and [analytika_services](../../packages/shared/analytika/services/README.md).

## Reading the device

The `daemon` getter of `ServiceImpl` is the one way to the device in a Fiber app: network, battery, memory, window, storage, thermal state and more. Each part is an `Observable`, which reads the device only while someone follows it:

```dart
Stream<bool> get canSync => daemon.network.stream
    .map((network) => network.isOnline && network.isMetered != true);
```

A screen that shows the network gets it from a service. See [Daemon](doc/service_core.md#daemon) for every part, what each platform reports, and the network check.

## Keeping preferences

A preference is declared once, typed, with its key, and read anywhere without `await`. `FiberServices.initialize()` loads every preference before the first `init()`, so read them in `init()`, not in a constructor:

```dart
abstract final class AppPreferences {
  static final PreferenceBoolean excited = PreferenceBoolean(key: 'excited');
  static final PreferenceStringOrNull token = PreferenceStringOrNull(
    key: 'token',
    encrypted: true,
  );
}
```

There are preferences for booleans, numbers, strings, string lists, dates, durations, enums and objects, each with an `OrNull` variant. See [Preferences](doc/service_core.md#preferences).

## Running jobs

A job is a task that survives a restart of the app: the queue keeps it in the database, retries it, and runs it once its requirements, such as the network, are met. Write the task, run `dart run fiber_services:build`, then enqueue it:

```dart
@Job('upload_photo')
final class UploadPhoto extends JobTask {
  final String photoId;

  const UploadPhoto(this.photoId);

  @override
  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

final id = await Jobs.enqueue(task: const UploadPhoto('42'));
```

`@Job('name', every: ...)` schedules a task at each start, and `@Job.background` runs one in a worker isolate. See [Jobs](doc/service_core.md#jobs).

## Storing data

The re-exported [database](../../packages/database/README.md) gives typed tables from your `@Table` models, and [json](../../packages/core/json/README.md) the `fromJson` and `toJson` of your `@Json` models. `FiberServices.initialize()` opens the encrypted database before your services start. `NetworkMediaStore`, from [network_media_services](../../packages/shared/network_media/services/README.md), lists and deletes the media the app keeps from the network.

## Starting and stopping

`FiberServices.initialize()` opens the database, starts the logs, the preferences and the job queue (paused), creates your services in order and awaits each `init()`, the one that starts the analytics included, then lets the jobs run. Its options are those of each part:

```dart
await FiberServices.initialize(
  log: const LogOptions(keepFor: Duration(days: 3)),
  jobs: const JobsOptions(concurrency: 3, workers: JobWorkers(2)),
);
```

Calling `initialize` again returns the future of the first call. When it throws, what it started is released and a later call tries again. It throws the `DatabaseSetupError` of the database, the `LogException` or `JobsException` of an invalid option, or what the `init()` of a service threw, such as an `AnalytikaException`.

`FiberServices.dispose()` stops the jobs, then releases your services (the last created first), the preferences, the analytics when a service started them, and the logs. `FiberServices.isInitialized` is an `Observable<bool>`, `true` between a completed `initialize` and the next `dispose`.

## Testing

Your tests import `package:fiber_services/testing.dart`, which exports `flutter_test` and every double. `FiberServicesTestBed.start` runs the generated `FiberServices.initialize` on a database and a key store in memory and no device, and releases everything at the end of the test:

```dart
import 'package:fiber_services/testing.dart';
import 'package:services/services.dart';

void main() {
  test('the analytics record from the start of the services', () async {
    await FiberServicesTestBed.start(
      initialize: FiberServices.initialize,
      dispose: FiberServices.dispose,
    );

    expect(Analytika.sessions.currentId, isNotNull);
  });
}
```

- `bed.database` is the database in memory, to read what your services wrote.
- `preferences: MemoryPreferencesStorage({'launches': '4'})` starts with stored preferences.
- `Daemon.instance.debugOverride(DeviceState(...))` sets what the device reports, and `Jobs.idle` lets the queue settle.
- `Log.logs.ofCurrentRun.value` lists what was logged, the newest first.

A widget test of the app reaches the bed through a `lib/testing.dart` of the services package that exports `package:fiber_services/testing.dart`, and starts it inside `tester.runAsync`:

```dart
final bed = await tester.runAsync(
  () => FiberServicesTestBed.start(
    initialize: FiberServices.initialize,
    dispose: () async => tester.runAsync(FiberServices.dispose),
  ),
);
await tester.pumpFiberApp(app());
```

To replace a service with a fake, register it under the type of its getter:

```dart
Services.register<TaskService>(service: FakeTaskService());
addTearDown(Services.dispose);
```

`testing.dart` also exports `openInMemoryDatabase()`, `MemoryKeyStore`, `LogDeviceSource.none()` and `AnalytikaDeviceSource.none()` for a test that calls `FiberServices.initialize` itself, and `startJobsForTest`, `JobsTestClock` and `FakeJobRequirements` for a test of the queue. See [Testing](doc/service_core.md#testing) and the [example app tests](../../example/app/test).

## What the import gives you

`package:fiber_services/fiber_services.dart` exports, besides `@Service`, `ServiceImpl`, the preferences, the jobs and `Daemon`:

| Package | What a service uses from it |
| --- | --- |
| [log](../../packages/core/log/README.md) | `Log`, `LogTag`, `LogWriter`, `LogOptions` |
| [database](../../packages/database/README.md) | `Database`, `DatabaseModule`, the typed tables (`@Table`, `TableClient`...), and the `sqlite3` types `CommonDatabase`, `ResultSet`, `SqliteException` |
| [json](../../packages/core/json/README.md) | `@Json`, `JsonException` |
| [env](../../packages/core/env/README.md) | `@Env`, `@EnvKey` |
| [analytika_services](../../packages/shared/analytika/services/README.md) | `Analytika`, `AnalytikaEvent`, `AnalytikaOptions`, `AnalytikaSender` |
| [network_media_services](../../packages/shared/network_media/services/README.md) | `NetworkMediaStore`, `StoredMedia`, `MediaUsage`, `MediaKind` |
| [observable](../../packages/core/observable/README.md) | `Observable`, `ObservableBoolean`, `ObservableInt`, `ObservableObject` and their `OrNull` variants, `ObservableDerived`, `ObservableList`, `ObservableMap`, `ObservableSet` |
| [parity](../../packages/core/parity/README.md) | `Parity`, `ParityProps`, `ParityIgnore`, `DeepEquality` |

A file can import it together with `package:fiber_app/fiber_app.dart`: the types both export, such as `Observable`, are the same. The `Row` type of `sqlite3` is left out, since it would clash with the `Row` widget; read the rows of a `ResultSet` as `for (final row in result)`. Money and measures are app packages: a service keeps an amount in plain values, such as minor units and a currency code.

## FAQ

### Undefined name 'FiberServices'

It is generated into your services package, not declared by `fiber_services`. Run `dart run fiber_services:build` in `services/`, then import `package:services/gen/services.g.dart`, or the library of your services package that exports it.

### ServicesNotInitializedError: No LaunchCounterService yet: await FiberServices.initialize() in main before runApp

Something read a service before `FiberServices.initialize()` completed, or after `FiberServices.dispose()`. Await it in `main` before `runApp`; in a test, start the bed or register a fake first.

### DatabaseNotEncryptedError: The SQLite of this app cannot encrypt its database

The `hooks` block is missing from the pubspec of the package you run. Add it, as in [Setup](#setup), then rebuild.

### ServiceNotRegistrableError: No service is read as LaunchCounterServiceImpl

`Services.register` takes the type of the getter, the interface, not the implementation: `Services.register<LaunchCounterService>(service: fake)`.
