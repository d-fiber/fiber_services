# fiber_services

The services side of a Fiber app in one dependency. `fiber_services` holds service_core, with the device, the jobs and the preferences, re-exports the packages your services use (logan, database, analytika and observable), writes `FiberServices` and `Services` into your `lib/gen/services.g.dart` and the registry of your `@Job` tasks into `lib/gen/jobs.g.dart` with one command, and gives your tests the doubles they start the services with.

It always comes with its sibling, [fiber_app](../app/README.md). Together they are the whole runtime of an app.

## Why

Every app needs the same things before its first frame: an encrypted database, the logs, the preferences, the analytics storage, then its own services, created in the order their constructors need. Done by hand, that is a long `main` that has to change each time a constructor does.

With `fiber_services`, you write each service as a class marked `@Service()`, run one command, and `main` awaits one generated call. Your services import one library:

```dart
import 'package:fiber_services/fiber_services.dart';
```

## Set up a project

A Fiber project is a small monorepo with two packages:

- `services/`, a Dart package that holds your `@Service` classes and the generated `lib/gen/services.g.dart`. It depends on `fiber_services` and nothing else.
- `app/`, the Flutter app. It depends on `fiber_app` and on `../services`.

The app reads `Services` and `FiberServices` from `package:services/gen/services.g.dart`, or from the library of the services package when it exports the generated file, as the [example](../../example/services) does in `lib/services.dart`.

### services/pubspec.yaml

This is the whole file: the build and test tools all come through `fiber_services`.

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

Give `fiber_app` and `fiber_services` the same `ref`. They share packages, and pub refuses one package coming from two different refs. The repository has a single release tag, such as `v1.0.0`, for both packages, which always have the same version.

### Why the hooks block is in both pubspecs

The `hooks` block picks the encrypted build of SQLite that the database of the app needs. Dart reads `hooks` only from the package you run `flutter run` or `flutter test` in, so each of them carries it.

- In `app/`, the app is the root. Without the block, the app ships the plain SQLite and `FiberServices.initialize()` throws a `DatabaseNotEncryptedError`.
- In `services/`, the block makes the tests of the services run on the same database as your users.

### Lints

`fiber_services` ships `lib/lints.yaml`: the lint rules of this repository, package imports, and the [services_lints](lints/README.md) analyzer plugin with the rules of Fiber services. The `analysis_options.yaml` of `services/` starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

After the first `pub get`, restart the analysis server once so it loads the plugin.

The plugin is the package `fiber_services_lints`, nested in `fiber_services` at `fiber/services/lints`. It ships with `fiber_services` and a project never declares it. It is a package of its own because the analysis server compiles a plugin with `dart compile`, which refuses Flutter and any package with build hooks, and `fiber_services` needs both. `fiber_services_lints` is pure Dart, and the CI fails as soon as it reaches Flutter or a package with build hooks, even through another package.

## Write a service

A service is an interface the rest of the app reads, and a class marked `@Service()` that extends `ServiceImpl`:

```dart
import 'package:fiber_services/fiber_services.dart';

abstract interface class LaunchService {
  int get launchCount;
}

@Service()
final class LaunchServiceImpl extends ServiceImpl implements LaunchService {
  late final int _launchCount;

  @override
  int get launchCount => _launchCount;

  @override
  Future<void> init() async {
    await AppPreferences.launchCount.update((count) => count + 1);
    _launchCount = AppPreferences.launchCount.value;
  }
}
```

Then generate `lib/gen/services.g.dart`, from the `services/` folder:

```sh
dart run fiber_services:build
```

While you work, keep it writing the file again on each change:

```sh
dart run fiber_services:watch
```

Your services package lists nothing else for them. Extra arguments are passed on, for example `dart run fiber_services:build --verbose`.

The file sits in `lib/src/app/`, so the service is read as `Services.app.launch`. The folder gives the group, and the interface name without `Service` gives the getter.

`ServiceImpl` hands every service three getters: `logan` (a `LogWriter`), `analytika` (an `AnalytikaWriter`) and `daemon`, the device. A service logs with `logan.info(...)`, records with `analytika.track(...)` and reads the network with `daemon.network.read()`, with nothing to inject. `daemon` is the only way to the device: no other package of Fiber reads it, and the app gets what it shows of it from a service. The same goes for the analytics: the app only has their capture, so a custom event, an error shown or a retry is recorded by a service with `analytika`, and the consent is read and set through a service that calls `Analytika.consent`.

The [service_core guide](doc/service_core.md) covers the rest: services that need other services, `lazy`, `order`, `internal`, `dispose`, and every preference type in its [Preferences section](doc/service_core.md#preferences).

## Start the app

`FiberServices` is not a class of this package. The command writes it into your services package, so `main` imports it from there:

```dart
import 'package:app/app.dart';
import 'package:fiber_app/fiber_app.dart';
import 'package:services/services.dart';

Future<void> main() async {
  await FiberServices.initialize();
  await runApp(app());
}
```

Keep this order: `main` awaits `FiberServices.initialize` before `runApp` starts the app side and shows the first screen, which reads your services. `FiberServices.initialize` makes sure the Flutter binding exists, so `main` needs nothing before it.

### What `FiberServices.initialize()` does, in order

1. Makes sure the Flutter binding exists.
2. Opens the shared encrypted database of the [database](../../packages/database/README.md) package.
3. Starts `Logan` (with `logan`), the preferences and `Analytika` (with `analytika`), together. `Analytika` captures nothing on the screen itself: the `runApp` of fiber_app starts that capture on the app side.
4. Starts the queue of [jobs](doc/service_core.md#jobs) (with `jobs`) on the registry of `lib/gen/jobs.g.dart`, paused: the jobs left running by a killed launch are queued again, the tasks marked `@Job('name', every: ...)` are scheduled, and your services can enqueue jobs in their `init()`.
5. Creates your services with `Services.initialize()`. Each service is created after the ones it needs, and its `init()` is awaited. Services that do not need each other run their `init()` at the same time. Every preference is already loaded, so a service reads its preferences in `init()`.
6. Lets the jobs run, now that every service a task may read exists.

Log entries written before the database opens are kept in memory and written once it does. Events tracked while the database opens are kept too, and written only if the user gave consent.

```dart
await FiberServices.initialize(
  logan: const LoganOptions(),
  jobs: const JobsOptions(concurrency: 2),
  analytika: const AnalytikaOptions(
    retentionDays: 30,
    sessionTimeout: Duration(minutes: 30),
  ),
  analytikaSender: null,
);
```

`AnalytikaOptions` says how long the sessions are kept and when a return from the background starts a new session. The capture of the taps, scrolls and screens is not a service: the `runApp` of fiber_app starts it on the app side, as `AnalytikaCapture.configure` sets it in `main`.

`JobsOptions` also sets the worker isolates of the `@Job.background` tasks, the jobs that compute rather than wait: `workers: JobWorkers(3)` for three of them, `JobWorkers.none()` to run them on the main isolate, and `workerSetup`, a top-level function each worker runs first. See [where tasks run](doc/service_core.md#where-tasks-run).

`analytikaSender` is what `Analytika.share.send()` uses to send the analytics to a server you choose. With `null`, they stay on the device.

Calling `initialize` again returns the future of the first call. If it throws, what it started is released, and a later call tries again. It lets the `DatabaseSetupError`s of the database package through unchanged, the `LoganException` of logan (an invalid `keepFor`, for example), the `AnalytikaException` of analytika (an invalid `retentionDays`, for example), and the `JobsException` of jobs (a `concurrency` of 0, for example).

### Stopping

`FiberServices.dispose()` stops the jobs first, so that no task runs on a service being released, then releases your services (the last created first), then the preferences, then ends the session of `Analytika` and the run of `Logan`. Your services can still read preferences, track and log while they release. In a test, call it after the app side stopped: start the services before `tester.pumpFiberApp`, whose tear down then runs first.

`FiberServices.isInitialized` tells you where you are. It is an `Observable<bool>`: `true` once `initialize` completed, `false` again once `dispose` started, and `false` after a failed `initialize`. The generated `Services.isInitialized` does the same for your services alone.

```dart
FiberServices.isInitialized.value;               // false
await FiberServices.initialize();
FiberServices.isInitialized.value;               // true
FiberServices.isInitialized.stream.listen(show); // true, then false after dispose
```

## What you get from one import

| Package | What it gives a service |
| --- | --- |
| [service_core](doc/service_core.md) | `@Service`, `ServiceImpl`, and `Daemon` with every part of the device, its eight enums included |
| [preferences](doc/service_core.md#preferences), through service_core | `PreferenceBoolean`, `PreferenceInt`, `PreferenceString` and the other preferences with their `encrypted` variants, `Preferences`, `MemoryPreferencesStorage`, `PreferenceEncryptionIssue` |
| [logan](../../packages/core/log/README.md) | `Logan`, `LogTag`, `LogWriter`, `LoganOptions` |
| [jobs](doc/service_core.md#jobs), through service_core | `Jobs`, `@Job`, `@Job.background`, `JobTask`, `JobOutcome`, `JobContext`, `RetryPolicy`, `JobsOptions`, `JobWorkers`, `JobRequirement`, `JobKey`, `JobInfo` |
| [database](../../packages/database/README.md) | `Database`, `DatabaseModule`, `DatabaseLease`, `DatabaseKeyStore`, and the typed tables: `@Table`, `@ColumnName`, `@Unique`, `@Indexed`, `@MigrationStep`, `TableClient`, the joins, `WriteResult` |
| The database types | `CommonDatabase`, `ResultSet`, `CommonPreparedStatement`, `SqliteException`, `SqliteUpdate`, `SqliteUpdateKind`, what a `DatabaseModule` reads and writes with |
| [analytika_services](../../packages/shared/analytika/services/README.md) | `Analytika`, `AnalytikaEvent`, `AnalytikaEventName`, `AnalytikaOptions`, `AnalytikaSender` |
| [network_media_services](../../packages/shared/network_media/services/README.md) | `NetworkMediaStore` to list, measure and delete the media the app keeps from the network, `StoredMedia`, `MediaUsage`, `MediaKind` |
| [observable](../../packages/core/observable/README.md) | `Observable`, `ObservableBoolean`, `ObservableInt`, `ObservableObject` and their `OrNull` variants, `ObservableDerived`, `ObservableList`, `ObservableMap`, `ObservableSet` |

money and measure are left out too: they are packages of the app, which fiber_app gives through `format`. A service keeps an amount or a measure in plain values, such as the minor units and the currency code of a price, and the app turns them into `Money` or a measure to write them. The CI fails when a package of the services side declares format, money, measure or common_kit.

The type of one row is left out on purpose: its name would clash with the `Row` widget of Flutter. Read the rows of a `ResultSet` without naming their type, as in `for (final row in result)`.

## service_core

service_core, the services built from their classes, the device, the jobs and the preferences, is part of `fiber_services`, in `lib/src` (see [Layout](#layout)), and its builders are those of `lib/builder.dart`, declared in `build.yaml` as `fiber_services|services`, `fiber_services|locator` and `fiber_services|jobs`. The device is read by the native code of this package, the `daemon` group of `android/`, `darwin/`, `windows/` and `linux/` (see [Native code](#native-code)): `fiber_services` is the one Flutter plugin of Fiber. The tables of the jobs and of the preferences are the modules `jobs` and `preferences` of `fiber_database:tables`, generated in `lib/gen/database.jobs.tables.g.dart` and `lib/gen/database.preferences.tables.g.dart`, with their history in `lib/gen/database.jobs.schema.g.dart` and `lib/gen/database.preferences.schema.g.dart`. The guide is [doc/service_core.md](doc/service_core.md), and its history before the move [doc/service_core_changelog.md](doc/service_core_changelog.md). A small app that shows it, with a page of the device, of the jobs and of the preferences, runs in [example](example) on Android, iOS, macOS, Windows and Linux; `flutter test integration_test` there reads the real device.

## The generated files

`dart run fiber_services:build` writes, in your services package:

- `lib/gen/services.g.dart`, with `Services` and `FiberServices`;
- `lib/gen/jobs.g.dart`, the list of your `@Job` tasks;
- for your `@Table` models, `lib/gen/database/tables.g.dart` and `lib/gen/database/schema.g.dart`, the history of your tables. Commit the history;
- for your `@Json` models, the part of each file under `lib/gen/json/`, in the same tree as `lib/`: `lib/src/task.dart` declares `part '../gen/json/src/task.g.dart';`.

## Testing

Your tests import one more library, `package:fiber_services/testing.dart`. It exports `flutter_test` and everything a test of the services needs, so the services package lists nothing else.

### The real services, in memory

`FiberServicesTestBed.start` runs the generated `FiberServices.initialize` on a database in memory, a key store in memory and no device, then releases everything at the end of the test. `fiber_services` cannot see the class the command writes into your package, so you hand it `FiberServices.initialize` and `FiberServices.dispose`:

```dart
import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';
import 'package:services/gen/services.g.dart';

void main() {
  test('the cart counts the launches', () async {
    final bed = await FiberServicesTestBed.start(
      initialize: FiberServices.initialize,
      dispose: FiberServices.dispose,
    );

    expect(Services.cart.cart.launches, 1);
    expect(
      Logan.logs.ofCurrentRun.value.map((entry) => entry.message),
      contains('Cart ready.'),
    );
    expect(
      bed.database.select(
        "SELECT value FROM preferences_values WHERE key = 'launches'",
      ),
      hasLength(1),
    );
  });
}
```

A few tips:

- Keep the bed: `bed.database` is the database in memory, to read what your services wrote, and `bed.keys` is the `MemoryKeyStore`.
- Pass `preferences: MemoryPreferencesStorage({'launches': '4'})` to start with stored preferences, and read `preferences.values` afterwards.
- `logan` prints nothing to the console by default. `analytika`, `jobs` and `analytikaSender` are passed as they are.
- The jobs run on the real clock and read their requirements from the device, through service_core: set the network with `Daemon.instance.debugOverride` for a job that requires it, and await `Jobs.idle` to let the queue settle.
- `Logan.logs.ofCurrentRun.value` lists what was logged (the newest first), and `Analytika.events.ofSession(Analytika.sessions.currentId!).value` what was tracked, once consent is granted.

### In a widget test

The app does not depend on `fiber_services`, so its tests reach the test bed through the services package: a `lib/testing.dart` there that exports `package:fiber_services/testing.dart`. Opening the database and the preferences waits for real futures, so start and release inside `tester.runAsync`:

```dart
testWidgets('the app opens on the tasks', (tester) async {
  final bed = await tester.runAsync(
    () => FiberServicesTestBed.start(
      initialize: FiberServices.initialize,
      dispose: () async => tester.runAsync(FiberServices.dispose),
    ),
  );
  await tester.pumpFiberApp(app());
  await tester.pumpAndSettle();
});
```

`pumpFiberApp` starts the app side as `runApp` does, and never starts the services. Tear downs run the last added first, so the stop of the app side it adds runs before `FiberServices.dispose()`, as it should.

### Fake services

A widget test that only needs services can put fakes in place. `Services.register` puts a fake behind the same getter the app reads:

```dart
final class _FakeTasks implements TaskService {
  @override
  Observable<List<String>> get titles =>
      const Observable(value: ['Buy bread'], stream: Stream.empty());

  @override
  Future<bool> add(String title) async => false;
}

testWidgets('a test shows the app with fake services', (tester) async {
  Services.register<TaskService>(_FakeTasks());
  addTearDown(Services.dispose);

  await tester.pumpWidget(app());
  await tester.pumpAndSettle();

  expect(find.text('Buy bread'), findsOneWidget);
});
```

`register` throws a `ServiceNotRegistrableError` for a type no service is read as, and a `ServiceAlreadyRegisteredError` if that service is already there.

Such a test may also start the app side with `tester.pumpFiberApp(app())`, which needs nothing from the services.

The app itself only sees the writing of logan, through `fiber_app`. A test of the app that checks what its views logged reads them with `Logan.logs`, which `testing.dart` exports for that purpose. In the same way, the app only has the capture of the analytics, and a test of the app reads what was recorded, or grants the consent, with `Analytika` from `testing.dart`.

### Starting by hand

If you call `FiberServices.initialize` yourself, `testing.dart` has every piece: `openInMemoryDatabase()` for `database`, `MemoryKeyStore()` for `keys`, `MemoryPreferencesStorage()` for `preferences`, and `LoganDeviceSource.none()` and `AnalytikaDeviceSource.none()` for the devices.

The [example](../../example/services) at the root of the repository is a services package tested this way, and its [app](../../example/app) starts it in widget tests and puts fakes in place with `Services.register`.

## FAQ

### Where is `FiberServices`? My import does not find it.

It is generated into your services package. Run `dart run fiber_services:build` in `services/`, then import `package:services/gen/services.g.dart`.

### Why does my services package not list build_runner?

`dart run fiber_services:build` and `dart run fiber_services:watch` do the generation, so the services package needs nothing more.

### Why does my services package not list flutter_test?

`package:fiber_services/testing.dart` exports it, and `openInMemoryDatabase()` opens the database in memory for you.

### Can a service read a preference in its constructor?

Read it in `init()`. `FiberServices.initialize()` loads every preference before the first `init()` runs, so a preference read there always has its stored value.

### Can a file import both fiber_app and fiber_services?

Yes. The types both libraries export, such as `Observable` or `AnalytikaEvent`, are the same ones, so nothing clashes.

### Does my app need to depend on logan or analytika?

No. Both come through this package, and `FiberServices.initialize()` starts them. A service uses the `logan` and `analytika` getters of `ServiceImpl`, a provider gets the same getters from `fiber_app`, and a view uses `Logan` and `Analytika` through `fiber_app`.

## Layout

`lib/src` holds one folder per family, the way `packages/flutter/lib/src` of Flutter has `widgets`, `material` and `services`. A family says what its code is for. Inside it, the folders say what their files are, such as `models/`, `errors/`, `sources/` and `annotations/`, or which part of the family they hold, and no folder is deeper than three levels under `lib/src`:

```
lib/src/
  service/       @Service and ServiceImpl, scope/ (what the generated Services runs on), startup/, errors/
  device/        Daemon: models/ (one folder per family of parts), follow/, hub/, sources/, network/,
                 adapters/ (the device handed to logan, analytika and the jobs), native/, web/
  jobs/          the queue: annotations/ (@Job), task/, models/, errors/, options/, engine/, host/,
                 worker/, store/, read/, registry/, requirement/, clock/, log/
  preferences/   Preferences: preference/ (numbers/, text/, time/), codecs/, store/, storage/,
                 database/, encryption/, errors/
  testing/       the test kit that lib/testing.dart exports, with jobs/ for the queue
  tooling/       what only runs at build time: services/ and jobs/ (the builders), build/ (the commands)
```

Every generated file of the package is in `lib/gen/`, away from the code written by hand: the tables and the histories of the jobs and of the preferences in `database/`, `<module>.tables.g.dart` and `<module>.schema.g.dart` (one module per entry of the option `modules` of `fiber_database:tables` in `build.yaml`), and in `bridge/<group>/` the Dart side of each native bridge, which `dart run tool/generate_bridge.dart` writes from its contract in `pigeons/<group>/`. No library of the package exports them: `lib/src` imports them, and an app reads the jobs and the preferences through `package:fiber_services/fiber_services.dart`.

```
lib/gen/
  database/                            jobs.tables.g.dart, jobs.schema.g.dart,
                                       preferences.tables.g.dart, preferences.schema.g.dart
  bridge/daemon/                       <part>.g.dart, one per contract of pigeons/daemon/
```

### Native code

The native code and the Pigeon contracts are grouped by feature. Today there is one group, `daemon`, which reads the device. A new group, such as `camera`, sits next to it with the same shape, so that it never touches the daemon:

```
pigeons/daemon/                                   the contract of each part (battery.dart, network.dart...)
lib/gen/bridge/daemon/                            the Dart side of each bridge, generated
android/src/main/kotlin/dev/caleb/
  FiberServicesPlugin.kt                          the plugin Flutter registers
  daemon/                                         package dev.caleb.daemon: DaemonPlugin, core/, identity/,
                                                  lifecycle/, parts/, events/, bridge/ (generated)
android/src/test/kotlin/dev/caleb/daemon/         the Kotlin tests of the daemon
darwin/fiber_services/Sources/fiber_services/
  FiberServicesPlugin.swift                       the plugin Flutter registers, on iOS and macOS
  daemon/                                         DaemonPlugin.swift, core/, identity/, parts/, events/,
                                                  bridge/ (generated)
linux/
  fiber_services_plugin.cc                        the plugin Flutter registers
  include/fiber_services/fiber_services_plugin.h
  daemon/                                         daemon_plugin.cc, core/, identity/, parts/, events/,
                                                  bridge/ (generated), test/
windows/
  fiber_services_plugin_c_api.cpp                 the plugin Flutter registers
  include/fiber_services/fiber_services_plugin_c_api.h
  daemon/                                         daemon_plugin.cpp, core/, identity/, lifecycle/, parts/,
                                                  events/, bridge/ (generated), test/
```

Flutter registers one plugin class per platform, `FiberServicesPlugin` (`FiberServicesPluginCApi` on Windows), which only starts each group: today `DaemonPlugin`. The C and C++ files include each other from the root of their platform, `#include "daemon/parts/battery/battery_bridge.h"`, so two groups may both have a `core/`. The Pigeon channels keep their names, `dev.flutter.pigeon.daemon.*`.

Adding a group, `camera` here:

1. Write its contracts in `pigeons/camera/`, with the paths of the group: `lib/gen/bridge/camera/`, `android/src/main/kotlin/dev/caleb/camera/bridge/` (package `dev.caleb.camera.bridge`), `darwin/fiber_services/Sources/fiber_services/camera/bridge/`, `windows/camera/bridge/` and `linux/camera/bridge/`.
2. Run `dart run tool/generate_bridge.dart`: it finds every folder of `pigeons/` by itself.
3. Write its native code in the `camera` folder of each platform, with a `CameraPlugin` that sets its bridges up, add its sources to `linux/CMakeLists.txt` and `windows/CMakeLists.txt`, and its C++ tests in `linux/camera/test/` and `windows/camera/test/`.
4. Start it from the plugin of each platform, next to the daemon: in `FiberServicesPlugin.kt` and `FiberServicesPlugin.swift`, keep it next to `daemon` and forward the attach and the detach to it; in `fiber_services_plugin.cc` and `fiber_services_plugin_c_api.cpp`, call its register function after the one of the daemon.

`tooling` uses `dart:io` and the analyzer, so no other family imports it: an app never ships the code of a builder or of `dart run fiber_services:build`. The annotations an app writes, `@Service` and `@Job`, stay with the code that reads them at run time, in `service` and `jobs`. The tables of the jobs and of the preferences are the modules of `lib/src/jobs/` and `lib/src/preferences/` in `build.yaml`. `test/src` follows the same tree, file by file. `dart run bin/check_services_sources.dart`, from `tool/ci` at the root of the repository, fails on a folder outside these families, on a folder deeper than three levels, on a runtime file that imports `tooling`, and on a generated `.g.dart` outside `lib/gen/`.

## Reference

| Name | What it is |
| --- | --- |
| `FiberServices.initialize(...)` | Generated. Opens the database, starts `Logan`, the preferences, `Analytika` and the jobs, paused, then creates the services and runs the jobs |
| `FiberServices.dispose()` | Generated. Stops the jobs, releases the services, the preferences, `Analytika` and `Logan` |
| `Services.<folder>.<name>` | Generated getter of one service |
| `Services.register<T>(service)` | Puts a fake behind a getter, for a test |
| `Services.dispose()` | Releases every service and every fake |
| `dart run fiber_services:build` | Writes `lib/gen/services.g.dart` once |
| `dart run fiber_services:watch` | Writes it again on each change |
| `dart run fiber_services:fix [files]` | Applies the quick fixes of the lint rules to the services, or to the files and folders given |
| `FiberServicesTestBed.start(...)` | Starts the generated services on doubles for a test, and releases them at its end |
| `openInMemoryDatabase()` | A new database in memory |
| `@Service()` | Marks a class the builder creates |
| `ServiceImpl` | Base of a service, with `init()`, `dispose()`, `logan`, `analytika`, `preferences` and `daemon` |
