## 11.0.0

Names every part of the services as the naming guide does: a service sets itself up with `initialize()` and says so with `isInitialized`, what it reads is reached through `all`, `key(k)` or `keys(ks)`, a stream is named `stream` and a callback subscription `follow`, and a function takes one positional parameter, or named ones from two on.

### Breaking

* A service sets itself up in `Future<void> initialize()` instead of `init()`, run once by the services, and `ServiceImpl` mixes in `Initializable`: `isInitialized` tells when it is ready, and its constructor is no longer `const`. Migration: rename each `init()` override to `Future<void> initialize() async`, and drop `const` from the constructors of the implementations.
* A service, a preference or the jobs read before they are set up throw the `NotInitializedError` of fiber_observable, which fiber_services exports, instead of `ServicesNotInitializedError` or `PreferencesNotInitializedError`. It is an `Error`, no longer a `StateError`: a test that expects `throwsStateError` expects `throwsA(isA<NotInitializedError>())`.
* The files that `dart run fiber_services:build` writes import what they need from `package:fiber_services/generated.dart` instead of `package:fiber_services/src/...`, and hold only the members their sources use, under one `// ignore_for_file: type=lint` line. Migration: run `dart run fiber_services:build` again.
* `@Job` takes its name as `name:`, `JobQueue.add` its task as `task:`, `PreferenceBoolean` its default value as `isOnByDefault:`, and every nullable preference but `PreferenceEnumerationOrNull` its key as its only positional parameter: `@Job(name: 'upload')`, `jobs.backup.upload.add(task: Upload(name))`, `PreferenceBoolean(key: 'k', isOnByDefault: true)`, `PreferenceStringOrNull('k')`. An encrypted preference is built with `.encrypted(...)` instead of `isEncrypted: true`. `dart run fiber_services:fix` moves `@Job('x')` and `PreferenceBoolean(defaultValue:)` to their new shape.
* The device is followed with `follow` instead of `watch`, the permissions are asked with typed options instead of booleans, and the storage of the preferences reads and writes through selections; the table below lists every name.
* The parity of `DeviceState`, `DeviceHardware`, `DevicePeripherals` and `DeviceAccess` gives each field under its own name, such as `isDataSaverOn` instead of `dataSaver`, so their `toString()` reads differently.
* `FiberServicesTestBed.start` hands the bed to `initialize`, a `Future<void> Function(FiberServicesTestBed bed)`, which reads its doubles from `bed.database`, `bed.keys`, `bed.log`, `bed.jobs`, `bed.logDevice`, `bed.analytikaDevice` and `bed.preferences`. Migration: run `dart run fiber_services:build` again; the generated `FiberServices.startForTest` does it.

| Before | Now | Kind |
| --- | --- | --- |
| `void init()` of a `ServiceImpl` | `Future<void> initialize()` | override |
| `ServicesNotInitializedError`, `PreferencesNotInitializedError` | `NotInitializedError` | type |
| `import 'package:fiber_services/src/...'` in generated files | `import 'package:fiber_services/generated.dart'` | import |
| `@Job('x', ...)` | `@Job(name: 'x', ...)` | parameter |
| `JobQueue.add(task, ...)` | `JobQueue.add(task: task, ...)` | parameter |
| `JobRequirements.watch(requirement)` | `JobRequirements.key(requirement).stream()`, returning a `JobRequirementAtKey` | method |
| `PreferenceBoolean(defaultValue: true)` | `PreferenceBoolean(isOnByDefault: true)` | parameter |
| `PreferenceX(key: 'k', isEncrypted: true)` | `PreferenceX.encrypted(key: 'k')` | parameter |
| `PreferenceXOrNull(key: 'k')`, `PreferenceXOrNull(key: 'k', isEncrypted: true)` | `PreferenceXOrNull('k')`, `PreferenceXOrNull.encrypted('k')` | parameter |
| `PreferenceEnumerationOrNull(key:, values:, isEncrypted: true)` | `PreferenceEnumerationOrNull.encrypted(key:, values:)` | parameter |
| `PreferencesStorage.readAll()`, `clear()` | `PreferencesStorage.all.get()`, `all.delete()` | method |
| `PreferencesStorage.write(key: k, json: j)`, `delete(k)` | `PreferencesStorage.key(k).save(j)`, `key(k).delete()` | method |
| `PreferencesStorage.close()` | `PreferencesStorage.dispose()` | method |
| `PreferencesStore.clear()` | `PreferencesStore.all.delete()` | method |
| `PreferencesStore.keys`, a `Set` | `PreferencesStore.all.get()`, a `List` | method |
| `PreferencesStore.jsonOf(k)`, `hasRow(k)`, `changesOf(k)` | `PreferencesStore.key(k).get()`, `key(k).exists()`, `key(k).stream()` | method |
| `PreferencesStore.save(key: k, json: j)`, `remove(k)` | `PreferencesStore.key(k).save(json: j)`, `key(k).delete()` | method |
| `Daemon.watch(topics:, onChange:)` | `Daemon.follow(topics:, onChange:)` | method |
| `Daemon.watchedTopics` | `Daemon.followedTopics`, a `List` | method |
| `DeviceAccess(isPasscodeSet: true)` | `DeviceAccess(true)` | parameter |
| `Permissions.requestAll([...])` | `Permissions.request([...])` | method |
| `LocationPermission.request(isAlways: true)` | `LocationPermission.request(use: LocationUse.always)` | parameter |
| `CalendarPermission.request(isWriteOnly: true)` | `CalendarPermission.request(access: CalendarAccess.writeOnly)` | parameter |
| `NotificationsPermission.request(isProvisional: true)` | `NotificationsPermission.request(access: NotificationsAccess.provisional)` | parameter |
| `PermissionRequest(kind:, precision:, isAlways:, isWriteOnly:, ...)` | `PermissionRequest.of(kind)`, `LocationRequest`, `CalendarRequest`, `NotificationsRequest`, `BluetoothRequest`, `BasicRequest` | type |
| `FakePermission.precision`, `isAlways`, `isWriteOnly` | `FakePermission.granted`, a `PermissionRequest` | method |
| `FiberServicesInitialize`, a function of named options | `Future<void> Function(FiberServicesTestBed bed)` | type |
| `openInMemoryDatabase()` of `testing.dart` | `inMemoryDatabase()` | method |
| `startLogForTest()` | removed: `FiberServicesTestBed` starts the logs | method |
| `runBackgroundJobs(registry: r)` | `runBackgroundJobs(r)` | parameter |
| `EventBookTesting`, `LogBookTesting` | `EventBookTestingExtension`, `LogBookTestingExtension` | type |
| `ServiceScope`, `ServiceSlot`, `ServicesStartup`, `runBackgroundJobs` and `registerPreferenceObjectCodec`, internal | public in `package:fiber_services/generated.dart`, for generated code | import |

### Changes

* The sources of the jobs are grouped by what they do: the values of a job, what an app declares, the storage, the scheduling of the wakes, the execution, the background wakes and the access of the services. No public type changes name or behaviour, and the files generated by `dart run fiber_services:build` keep their imports.
* The sources of the device are grouped the same way: its values, its sources, its topics, and the native and web platforms that read it; the events keep their declaration apart from their hub.
* The preferences keep their key apart from the preferences built on it, one folder per family of value, and their database with their storage; the startup of the services keeps its bridges to the device and the analytics apart; the helpers of `testing.dart` are grouped by what they fake.
* The build keeps its generators apart from its commands and the helpers they share: the parts of the jobs, the events and the analytics are placed by one layout, and `jobPartPath`, `eventPartPath` and `analytikaPartPath` give the same paths.
* Requires `fiber_blackbox` 3.0.0, `fiber_chrono` 3.0.0, `fiber_database` 3.2.0, `fiber_lint` 1.6.5, `fiber_log` 5.0.0, `fiber_observable` 4.0.1, `fiber_parity` 3.0.0, `fiber_services_analytika` 6.1.0, `fiber_services_blackbox` 3.0.0, `fiber_services_chrono` 3.0.0 and `fiber_services_lints` 6.0.0 or later, their latest versions.
* `analysis_options.yaml` turns on the naming rules of `fiber_lint` 1.6.5, and the code holds no `ignore` comment.
* `Analytika.defaultDevice` is set and reset by the services startup, as services_analytika 6.1.0 makes it public.

## 10.0.0

Moves the packages fiber_services exports to their latest major versions, so that the services of an app have one dependency to raise.

### Breaking

* `fiber_services_analytika` 5.0.0, exported (through 4.0.0 and 5.0.0): `AnalytikaSender` is the type of a function, `Future<void> Function(String export)`, instead of an interface with one `send` method. Migration: give `Analytika.initialize(sender:)` a function, or the `send` of the class that sent before: `sender: HttpAnalytikaSender().send`.
* `fiber_services_analytika` 5.0.0, exported, also refuses inputs and changes what an app reads back:
  * `Analytika.track` refuses a blank event name with `AnalytikaErrorCode.emptyEventName`, and a name longer than 128 characters or fields larger than 8 KiB of JSON with the new `AnalytikaErrorCode.eventTooLarge`; a `Funnel` whose `within` is zero or negative is refused with `AnalytikaErrorCode.invalidQuery`. Migration: keep the names and fields of an event small, and add an `eventTooLarge` case to an exhaustive `switch` over `AnalytikaErrorCode`.
  * A NaN or infinite number in the fields of an event is recorded as `null` instead of the text `NaN` or `Infinity`.
  * The fields of a `RecordedEvent` read back are unmodifiable: copy them, `{...event.fields}`, before changing them.
  * `Analytika.share` exports only the runs of the sessions its query takes, and a funnel with a `within` window starts again from the latest first step, so its conversion goes up when steps are retried.
* `fiber_json` 2.0.0, exported: a `BigInt` text of more than 10 000 characters, NaN and the infinities read by `JsonDouble` and `JsonNum`, a value nested deeper than `Json.maxDepth` or not of JSON in an `Object?` field, an `int` key an `int` cannot hold and a date offset past 23:59 are refused when read, and an `Object?` field reads an unmodifiable copy. Migration: none for JSON that `jsonDecode` reads from a well-formed body; copy an `Object?` field before changing it.
* `fiber_env` 2.0.0, exported: a hexadecimal value past 64 bits in a `.env` file stops the build, and the messages of a refused value no longer quote it.
* `fiber_database` 2.0.1, exported: `Database`, `SqlValues` and `ValueEquality` are extension types, `like` refuses a pattern holding the NUL character, and `importJson` refuses a backup holding a value the tables cannot read. Migration: none for code that calls their members.
* `fiber_parity` 2.0.0, exported, with `fiber_log` 4.0.0, `fiber_observable` 3.0.4, `fiber_services_blackbox` 2.0.1, `fiber_services_chrono` 2.0.1 and `fiber_blackbox` 2.0.2 and `fiber_chrono` 2.0.2: their values and the parities of the services compare by the rules of fiber_parity 2.0.0, which differ in three edge cases: a map keyed by NaN compares its values, a set or a map with an equality of its own is compared by its contents, and an `int` equals a `double` only when the `double` holds exactly that `int`. Migration: none for values built from ordinary numbers and typed fields.

### Changes

* Requires `fiber_blackbox` 2.0.2, `fiber_chrono` 2.0.2, `fiber_database` 2.0.1, `fiber_env` 2.0.0, `fiber_json` 2.0.0, `fiber_lint` 1.5.0, `fiber_log` 4.0.0, `fiber_observable` 3.0.4, `fiber_parity` 2.0.0, `fiber_services_analytika` 5.0.0, `fiber_services_blackbox` 2.0.1, `fiber_services_chrono` 2.0.1, `fiber_services_lints` 5.2.1, `fiber_services_network_media` 1.1.1 and `sqlite3` 3.9.4 or later, their latest versions, and is tested with `fiber_analytika` 2.1.2.
* `lints.yaml` turns on `fiber_services_lints` 5.2.1.

## 9.0.2

* The build that writes `lib/gen/traced.g.dart` picks the timed services without a record pattern: the file it writes is the same.
* `worker_crash.dart` has a blank line after its Fiber header, and the tests compare fields one by one in place of records.

## 9.0.1

* The example of `FiberServices`, in its documentation and in the `services.g.dart` the build writes, starts the app with `App` of fiber_app 7, in place of `AppRoot`, which fiber_app 7 renamed.

## 9.0.0

### Breaking

* Requires `fiber_services_analytika` 3.0.1, which this package exports, so its breaking changes reach the apps on `fiber_services`: the reads of `Analytika` cover only what the retention keeps.
* `Analytika.reports.adoption` counts the sessions kept: `uses`, `sessions`, `firstUsedAt` and `lastUsedAt` no longer count the sessions the retention or `Analytika.sessions.clear()` deleted, and `share` is out of the sessions kept instead of every session since the first launch.
* `Analytika.reports.timeToFirst` and the `timeToFirst` of each tracked event give `null` once the first session is deleted.
* `RetentionReport.longestStreak` covers the days the retention keeps.

### Fixes

* At each launch, then once a day, Analytika deletes everything dated older than its `retentionDays`, 30 days by default and at most: the sessions with their screens, taps, events and uses of the features, the runs and the days of use. Only the first launch, the first version, the count of sessions and the retention milestones are kept longer.
* Requires `fiber_blackbox` and `fiber_services_blackbox` 1.0.1: `Blackbox` deletes the crashes older than `keepFor` at each start, also in a background wake, not only when a crash is written.

## 8.1.1

### Fixes

* Android: a permission dialog closed without an answer, with the back key or a tap outside, no longer makes the permission `permanentlyDenied` for good. The plugin now keeps, for each permission, how the last request ended: closed without an answer, the status stays `notDetermined`; refused once, it is `denied`; refused a second time, or answered by the system at once without a dialog, it is `permanentlyDenied`, also after a restart. When the plugin is unsure, it reports `denied`, which the app may ask again, never `permanentlyDenied`. After `openSettings()`, a permission the user may have changed there can be asked again.
* iOS: `location.request()` returns once the user answered the alert, no longer one second after it showed, with the status, the precision and "always" the user chose. `request(isAlways: true)` from `notDetermined` asks "while in use" first, then "always", as iOS recommends.
* iOS and macOS: a permission changed outside the app, in the settings, now updates its `status` when the app comes back to the foreground, as on Android.
* iOS: a precise location request throws `PermissionSetupError` when `Info.plist` lacks the `FiberPrecise` entry of `NSLocationTemporaryUsageDescriptionDictionary`, which `fiber build` writes, instead of asking for a precision iOS cannot explain.
* `Blackbox` keeps a background job whose worker isolate stopped without an error, as a crash of type `IsolateExit`. The crash of a worker now keeps the type and the message of the error, such as `StateError` and `Bad state: …`, and the call of its job, `Job.<name>`, as its service and method.

## 8.1.0

### New

* Background jobs run with the app in the background or closed, on Android and iOS. A `@Job('x', isBackground: true)` task needs nothing new: while the app runs it goes on in a worker isolate, and otherwise the system wakes the app for it. On Android, WorkManager keeps one wake per set of requirements; on iOS, `BGTaskScheduler` keeps one app refresh and one processing request. A wake starts the jobs in the queue of the app when its process still lives, or in an engine of its own, through `fiberBackgroundJobs`, which the build now writes in `lib/gen/services.g.dart`.
* `JobContext.idempotencyKey`: the same for every attempt of a job, new for each run of a periodic job, to send to a server that keeps it, as the `Idempotency-Key` header.
* `JobContext.remaining`: the time left before the system ends the wake that runs the attempt, `null` while the app runs.
* An attempt holds a lease that it renews while it runs, so that two queues on one database, the app and a wake, never run a job twice at the same time, and an attempt whose lease was taken over cannot overwrite the result.
* An attempt the system stops is put back without counting; after three such stops in a row, the next one counts as a failed attempt of kind `interrupted`, so that a job too long for the system never loops.
* A wake keeps what the app keeps: the queue writes its logs, each run of a job is timed by `Chrono` with the origin `job`, and a task whose worker dies is kept by `Blackbox`, each with the device of the moment. The wake follows the `log`, `chrono` and `blackbox` options given to `FiberServices.initialize()`, so nothing is kept more than 30 days.
* A background job that runs in a worker isolate while the app is open is timed by `Chrono` too, as `Job.<name>`; a worker that dies is a failed call.
* `JobsErrorCode.backgroundNotConfigured`: on iOS, a debug build stops at `FiberServices.initialize()` with the lines to add when the setup of the background jobs is missing; a release build logs it and runs the background jobs only while the app is open.

### Setup on iOS

`dart run fiber_services:fix` adds both, or by hand:

* in `AppDelegate.application(_:didFinishLaunchingWithOptions:)`, before it returns, with `import fiber_services`:

  ```swift
  FiberServicesPlugin.registerBackgroundJobs { engine in
    GeneratedPluginRegistrant.register(with: engine)
  }
  ```

* in `Info.plist`, `UIBackgroundModes` with `fetch` and `processing`, and `BGTaskSchedulerPermittedIdentifiers` with `$(PRODUCT_BUNDLE_IDENTIFIER).fiber.jobs.refresh` and `$(PRODUCT_BUNDLE_IDENTIFIER).fiber.jobs.processing`.

### Limits

On iOS, the system decides when a background job runs: `runAt` and `every` are the earliest times, not appointments. A job may wait hours, or until the next launch. If the user closes the app from the app switcher, iOS doesn't wake it again until the user opens it. On Android, a force-stopped app isn't woken until the user opens it, and an app the user hasn't opened for days runs its jobs about once a day. On the web and on desktop, jobs run only while the app is open. In all cases a job can run more than once: use `context.idempotencyKey`.

A background task still cannot write logs or events itself, in a wake or in the app: it returns what is worth logging in its result, which the queue logs with each attempt (#52).

### Changes

* Requires `fiber_database` 1.2.2 or later, its latest version: a wake that opens the database while the app writes to it, or the app that starts during a wake, waits for the lock instead of failing at once.
* Requires `fiber_observable` 3.0.3 and `fiber_services_lints` 5.1.0 or later, their latest versions. `lib/lints.yaml` asks for `fiber_services_lints` 5.1.0.

## 8.0.0

### Breaking

* Removes `DeviceAccess.isNotificationEnabled` and `AccessMessage.notificationsEnabled`. `permissions.notifications.status` replaces them, and also tells when the notifications are provisional or not asked yet.
* `FiberServicesPlugin` on Android is now `ActivityAware`, so that it can show the dialogs of the permissions.

### New

* A service reads and asks the permissions of the device through the `permissions` getter of `ServiceImpl`. There is no annotation: the use is the declaration.

  ```dart
  Observable<PermissionStatus> readCamera() => permissions.camera.status;

  Future<PermissionStatus> requestCamera() => permissions.camera.request();
  ```

  * There are 16 permissions: `camera`, `microphone`, `location`, `photos`, `savePhotos`, `audioFiles`, `notifications`, `contacts`, `calendar`, `reminders`, `bluetooth`, `motion`, `speech`, `tracking`, `biometrics` and `exactAlarm`.
  * Each permission has a `status` that follows the settings, `isRationaleNeeded`, `request()` and `openSettings()`.
  * Some requests take options: `location.request(precision:, isAlways:)`, `calendar.request(isWriteOnly:)`, `notifications.request(isProvisional:)` and `bluetooth.request(uses:)`. `photos.selectMore()` shows the picker of limited photos.
  * Requests run one at a time, and two requests of the same permission share one dialog. `requestAll` asks one permission after the other.
  * A permission the platform lacks is `PermissionStatus.unavailable`.
  * A request that the native files of the app do not declare throws `PermissionSetupError` before the system is asked.
* The build finds each `permissions.<permission>` of the services with its options and writes `lib/gen/permissions.json`. That file holds the permissions, their uses, and what `Info.plist`, `AndroidManifest.xml` and the macOS entitlements need. `fiber build` reads it to write them.
  * The build stops when `permissions` is kept in a variable, or when an option of `request` is not a constant.
  * `FiberServices.initialize` reads the status of these permissions before the first `init()`.
* iOS and macOS never link a framework that needs a usage key. Each one is loaded when a permission of it is first read.
* Android asks for the background location after the location in use, as the system requires.
* The web goes through the Permissions API. Windows and Linux grant every permission they support.
* `bed.permissions` (`FakePermissions`) sets the answers of the user in a test, and records the requests and the openings of the settings.

## 7.0.0

### Breaking

* Depends on fiber_services_analytika 2.0.0 and fiber_services_lints 5.0.1, which remove `AnalytikaEvent`, `analytika.track` and `Analytika.events.track`, with the rule `analytics_event_name`. A service declares its events in an `@Analytics` group instead. Depends on fiber_lint 1.2.10, whose `single_parameter_positional` leaves the named parameters of a `@Track` method alone.

### New

* Writes the events of the services from their `@Analytics` groups. A group is an `abstract final class` in the file of its service, each event a `@Track()` method whose named parameters are its fields:

  ```dart
  @Analytics(tag: 'payment')
  abstract final class PaymentAnalytics {
    @Track()
    void succeeded({required int amountCents, required PaymentMethod method});
  }
  ```

  The builder `analytika` writes its part under `lib/gen/analytika/`, in the tree of the file, which the file declares with `part`. The service sends `analytika.payment.succeeded(amountCents: 1200, method: PaymentMethod.card)`, recorded as `payment_succeeded` with the fields `amount_cents` and `method`, and reads `analytika.payment.succeeded.count`, `countSince`, `lastAt` and `timeToFirst`, `analytika.funnel(steps: [...])` and `analytika.session`.
  * A field is a number, a bool, an enum, an extension type over a number or a bool, or a `@Json` model of them, each nullable or not: a null field is left out, an enum is written by its name, and a model by each key of its `toJson`, after the name of the parameter. The build refuses a `String`, a `Duration`, a name of personal data such as `email` or `userId`, and the rest, as the rules `analytics_field_type` and `analytics_no_personal_data` do in the editor.
  * The build also refuses what the rules of the `@Log` groups refuse: a group that is not `abstract final`, a method without `@Track` or that returns a value, a parameter by position, a tag or a name not in snake_case, a getter `AnalytikaWriter` already has, two groups with one tag and two events with one name in the package.
* `Services.analytika` reaches the groups of the package, for a test: `expect(Services.analytika.payment.succeeded.sent, [const PaymentSucceededSent(amountCents: 1200, method: PaymentMethod.card)])`. `FiberServicesTestBed.start` keeps what the events are sent with, and `package:fiber_services/testing.dart` exports `sent`.
* `lints.yaml` turns on fiber_services_lints 5.0.1, with the rules of the `@Analytics` groups.
* `dart run fiber_services:fix` builds again when an `@Analytics` group changed.

## 6.1.1

### Fixes

* The Windows plugin compiles again: the Blackbox files now include `winsock2.h` before `windows.h`, as the device files do, so the two no longer clash.
* On Windows, a native crash written before the crashes of the last run were read no longer overwrites them: each crash is added at the end of the file.

### Changes

* CI builds the example app for Linux and Windows, makes it crash natively (SIGSEGV and SIGABRT on Linux, an access violation on Windows), starts it again and checks that `Blackbox` kept the crash with the device of that moment.

## 6.1.0

### New

* Times every call of a service with `Chrono`, from `fiber_services_chrono`, which `fiber_services` exports. `dart run fiber_services:build` writes `lib/gen/traced.g.dart`: a `Traced` class around each service with a contract, which times each sync and `Future` method. Getters, setters, `Stream` and `Observable` members are passed through. The start of the services, each `init()`, each initializer and each run of a job are timed too, so a call made inside another one is kept as its child.
  * `@Service(isTraced: false)` leaves a service out. A method whose service gives a default its contract does not give stops the build, since the traced class could not keep it.
  * `Chrono.instance` reads the calls kept on the device: `between`, `after`, `before`, `ofService`, `ofMethod`, `slowest`, `failures`, `offline`, `where`, `byId`, `tree`, and deletes them with the same filters.
* Keeps every crash with `Blackbox`, from `fiber_services_blackbox`, which `fiber_services` exports: the uncaught errors Logan sees, a job that fails in its isolate, and the crashes of the native code, read at the next start. On Android, the uncaught exceptions of the JVM; on iOS and macOS, the uncaught `NSException` and the fatal signals; on Linux, the fatal signals; on Windows, the unhandled structured exceptions. A crash keeps the call that failed when there is one.
  * `Blackbox.instance` reads the crashes: `between`, `after`, `before`, `ofKind`, `ofType`, `ofService`, `ofMethod`, `fatal`, `offline`, `where`, `byId`, and deletes them with the same filters.
* Every call and every crash keeps the device of that moment: the network and whether it was online, the battery, the heat, the memory, the free storage, the locale, the time zone, the system, the model and the version of the app. It is read from `Daemon`, which `fiber_services` keeps in memory, so a call costs no read of the device.
* Nothing leaves the device. The calls and the crashes are kept 30 days at most, the default: `FiberServices.initialize(chrono: ChronoOptions(...), blackbox: BlackboxOptions(...))` keeps them less, or turns them off.
* Requires `fiber_log` 3.3.0, `fiber_observable` 3.0.2, `fiber_services_analytika` 1.2.0 and `fiber_services_lints` 4.4.0 or later, their latest versions. `lib/lints.yaml` asks for `fiber_services_lints` 4.4.0.
* The library documentation of `fiber_services` names `package:fiber_app/mobile.dart`, `desktop.dart` or `web.dart` as the import of the app.

## 6.0.1

### Changes

* Requires `fiber_analytika` 1.0.6, `fiber_database` 1.2.1, `fiber_log` 3.1.1, `fiber_observable` 3.0.1, `fiber_services_analytika` 1.1.1, `fiber_services_lints` 4.3.1 and `fiber_services_network_media` 1.0.4 or later, their latest versions.

## 6.0.0

### Breaking changes

* Requires `fiber_observable` 3.0.0, which `fiber_services` exports: `ObservableBoolean` and `ObservableBooleanOrNull` set their value with `set(true)` and `set(false)`. `setTrue()` and `setFalse()` are gone.

### Migration

`dart fix --apply` writes `set(true)` for `setTrue()` and `set(false)` for `setFalse()`.

| 5.x | 6.0.0 |
| --- | --- |
| `_isBusy.setTrue()` | `_isBusy.set(true)` |
| `_isBusy.setFalse()` | `_isBusy.set(false)` |

### New

* Adds events between services: a service tells the others that something happened without depending on them. An `@Event('payment_succeeded')` class, with final fields and a const constructor, lives in the file of the service that sends it, above its contract. That service sends it with `events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId))`, and any service listens to it once, from its `init()`, with `events.payments.paymentSucceeded.listen((paymentSucceeded) => ...)`.
  * `send` returns once every listener has run, in the order they listened. An event sent by a listener is delivered after the one it listens to.
  * The events sent while the services start are held until every `init()` has run. The listens are closed when the services stop, as between two tests.
  * A listener that throws is logged under the tag `events`, and the others still run. In a debug build, and so in a test, its error is also thrown where it listened.
  * Events live in memory only. The app neither sends nor listens to them.
* `dart run fiber_services:build` writes the part of each file of events under `lib/gen/events/`, and `lib/gen/events/events.g.dart` for the folders. The part gives `send` to the file of the event alone. The build refuses an event it could not write, two events of one name, and `events` in a background job.
* `FakeEvents`, in `lib/gen/fakes.g.dart`, lets a test send an event without its service, `FakeEvents.payments.paymentSucceeded.send(...)`, and list what the services sent, `FakeEvents.payments.paymentSucceeded.record()`.
* `dart run fiber_services:fix` adds the part of a file of events and the import of `lib/gen/events/events.g.dart`, and removes the part of a file that no longer declares events.
* `JobTask.events` sends the events of the file of a job.
* Requires `fiber_database` 1.2.0, `fiber_log` 3.1.0, `fiber_services_analytika` 1.1.0 and `fiber_lint` 1.2.9, which follow `fiber_observable` 3.0.0.
* Requires `fiber_services_lints` 4.2.0, also in `lib/lints.yaml`. Its rules on events report an event sent from another file, a listen that does not run once from `init()`, and `EventHub` or `FakeEvents` in a service.
* The dartdoc of `JobTask.every` reads the service with `context.service<BackupService>()`.

## 5.1.0

* The `name` of `@Service` is written in snake_case, like the name of a `@Job`, and its lowerCamelCase form is the getter: `@Service(name: 'user_preferences')` gives `Services.settings.userPreferences`. The build refuses another form, such as `'userPreferences'`, and its message gives the snake_case form to write.
* The `tag` and the `name` of `@Log` are written in snake_case: requires `fiber_log` 3.0.0. The getters on `log` stay the same. The entries written before keep their old tag.
* Requires `fiber_services_lints` 4.1.0, whose `service_name_format`, `log_name_format` and `table_name_format` report these names, and the names of the tables, views and columns, with a quick fix.

Migration: run `dart run fiber_services:fix`. It writes each `name` of `@Service` and each `tag` and `name` of `@Log` in snake_case; no getter changes, so no call changes. Then run `dart run fiber_services:build`.

## 5.0.1

* Requires the latest `fiber_database` (1.1.3), `fiber_log` (2.0.3), `fiber_services_analytika` (1.0.4) and `fiber_services_network_media` (1.0.3), and tests against `fiber_analytika` 1.0.5.

## 5.0.0

### Breaking changes

* `PreferenceBoolean` names its default value `defaultValue:`, like every other preference: `PreferenceBoolean(key: 'k', isOnByDefault: true)` is now `PreferenceBoolean(key: 'k', defaultValue: true)`, still `false` when it is not given. `isOnByDefault:` is gone. The other preferences already take `key:`, `defaultValue:` and `isEncrypted:`, plus `values:` for an enumeration and `min:` and `max:` for a number.
* A queued job whose name no `@Job` carries is no longer failed with `JobErrorKind.unknownJob`: it waits, untouched, and runs once a version of the app knows its name again. The queue reads past it, so the other jobs still run. A periodic job whose class is gone waits too: to stop a periodic job for good, remove its `every` first, which cancels it at the next start.

### Migration

`dart run fiber_services:fix` does this line, and every line of the table of 4.0.0, so a package of 3.x moves to 5.0.0 in one run.

| 4.0.0 | 5.0.0 |
| --- | --- |
| `PreferenceBoolean(key: 'k', isOnByDefault: true)` | `PreferenceBoolean(key: 'k', defaultValue: true)` |

### New

* A job saved before a parameter was added runs again: the build reads a parameter the saved job lacks as the default value of its constructor, or `null` when it is nullable, and ignores a field the task no longer has. A parameter added to a job already shipped needs a default value or a nullable type, as `job_param_needs_default` of `fiber_services_lints` says.
* `@Job('upload_photo', previousNames: ['send_photo'])` reads the jobs saved under the names a job had before. A previous name taken by another job, or the job's own name among its previous names, stops the build, and a registry where a name is taken twice is refused at start. A periodic job saved under a previous name is cancelled, and scheduled again under its name.
* `lints.yaml` turns on `fiber_services_lints` 4.0.1, which follows the jobs of 4.0.0 and adds `service_helper_inline`. Requires `fiber_services_lints` 4.0.1.

## 4.0.0

### Breaking changes

* `@Job` has one shape: `const Job(this.name, {this.isBackground = false})`. `Job.background` and `every:` are gone, and `JobRunner` is no longer public. `JobType` reads `isBackground` too.
* A periodic task overrides `JobTask.every`, `Duration? get every => null` by default. The queue builds the task itself at start, from a const constructor without parameters, and schedules it under the name of its `@Job`: changing `every` keeps the job and its next run, removing it cancels the job at the next start, and the job never ends, even after a failure. An interval that is not positive stops the start with a `JobsException` of code `invalidOptions`. `unique` counts for nothing on a periodic job.
* The code of the jobs follows the layout of the log messages: no more `lib/gen/jobs.g.dart`. Each file that holds a `@Job` class declares `part '../../gen/jobs/<folders>/<file>.g.dart';`, the part holds a private codec per task and one public `const JobType` (`uploadBackupJobType`), and the registry is `FiberServices.jobRegistry` of `lib/gen/services.g.dart`, the aggregate that already hands it to `FiberServices.initialize`.
* A service no longer calls the static `Jobs`: it goes through `ServiceImpl.jobs`, a `JobsWriter`. The build writes, in the part of each file, a member per job under the folders of the file, as for `Services`: `jobs.backup.uploadBackup` is a `JobQueue<UploadBackup>` with `add(task, {after, runAt})`; the member of a periodic job is a `PeriodicJob`, which only reads it. These members are seen in their file alone, so a service adds only the jobs of its own file. `JobsWriter` also carries `cancel`, `retry`, `pause`, `resume`, `isPaused`, `byId`, `byKey`, `attempts`, `pending`, `running`, `done`, `failed`, `cancelled` and `ofState`. The screens still read `Jobs`.

### Migration

`dart run fiber_services:fix` does every line of this table, then runs the build: it adds the missing `part`, deletes `lib/gen/jobs.g.dart` and rewrites the files that read its registry.

| 3.x | 4.0.0 |
| --- | --- |
| `@Job.background('x')` | `@Job('x', isBackground: true)` |
| `@Job('x', every: d)` | `@Job('x')` and `@override Duration? get every => d;` in the class |
| `lib/gen/jobs.g.dart` | `part '../../gen/jobs/<folders>/<file>.g.dart';` in each file of jobs |
| `ServicesJobs.registry` | `FiberServices.jobRegistry` |
| `Jobs.enqueue(task: X(...), after: a, runAt: t)` in a service | `jobs.<folders>.x.add(X(...), after: a, runAt: t)` |
| `Jobs.cancel(id)`, `Jobs.retry(id)`, `Jobs.pending` in a service | `jobs.cancel(id)`, `jobs.retry(id)`, `jobs.pending` |
| `Services.backup.backup.backUp()` in a task | `context.service<BackupService>().backUp()` |

The last line is by hand. A task enqueued by hand in a service for another file, or a periodic task enqueued by hand, is left to the lints.

### New

* A task reads the service of its file: `await context.service<BackupService>().backUp();`. The build refuses another type, a file without a service and a background task; at run time, another type throws a `JobsException` of the new code `serviceUnavailable`. The service is the one the app started, or the fake a test registered; a lazy service is created on demand. `FiberServices.jobService` gives it to `startJobsForTest(services:)`.
* `JobTask` gains `log`, `analytika` and `daemon`, as in `ServiceImpl`. A background task cannot use them: the build says so, and the task returns what is worth logging in its result.
* `JobRequirement.batteryNotLow` (more than 20 percent left or charging, and not in power saving) and `JobRequirement.storageNotLow` (at least 1 GiB free), checked on mobile and desktop like `charging` and refused on the web.
* `JobParams.bytesToJson` and `JobParams.bytesFromJson`, which the parts use for a `Uint8List`.
* The example service adds its jobs through `jobs`, and its hash job is `@Job('hash', isBackground: true)`.

## 3.2.2

* `lints.yaml` turns on `fiber_services_lints` 3.1.4, whose `service_json_by_hand` reads a `List` or a `Map` as JSON only when its elements, or its keys and values, are JSON too: a helper that builds a list of models is left alone. Requires `fiber_services_lints` 3.1.4.

## 3.2.1

* `lints.yaml` turns on `fiber_services_lints` 3.1.3, which reads the services of `fiber_web_services` like those of `fiber_services`, and whose `contract_observable_state` leaves alone a getter that never changes, such as one kept in a `final` field of a fixed type, and every getter of an internal contract.
* Requires the latest `fiber_database` (1.1.2), `fiber_lint` (1.2.8), `fiber_log` (2.0.2), `fiber_services_analytika` (1.0.3), `fiber_services_network_media` (1.0.2) and `fiber_services_lints` (3.1.3), and tests against `fiber_analytika` 1.0.4.

## 3.2.0

* `dart run fiber_services:fix` runs the build each time the fixes create or change a group of log messages or a `part`, then fixes again until a round changes nothing the build reads. The fix of `typed_log_messages_only` turns a `Logan.info(message: ...)` into a typed message, and the call it writes, `log.<group>.<message>()`, resolves in the same command. A `part` whose file is missing is built first, and the command stops after 5 builds if the log messages keep changing.

## 3.1.0

* The builder writes `lib/gen/fakes.g.dart`, with a fake of the contract of each service for the tests: `FakeCounterService(count: const Observable.constant(3), increment: () async {})` implements `CounterService` with the members it is given, by name, and throws a `FakeMemberMissingError` that names any member it was not given. A getter whose type allows `null` reads `null` when it is not given.
  * A method keeps its signature: the test gives a function of the same parameters, named parameters and defaults included. A setter is given as `setName`.
  * Each library is imported with only the names the fakes use, from the public library the contract imports them from.
  * A contract with a private member or an operator, or a default value behind an import prefix, gets no fake.
* `FakeMemberMissingError` comes with `package:fiber_services/testing.dart`.
* Requires `fiber_observable` 2.1.0, for `Observable.constant`.
* `lints.yaml` turns on `fiber_services_lints` 3.0.0, whose `service_json_by_hand` reports a JSON conversion written by hand in a service: the model writes its own JSON with `@Json()`. Requires `fiber_services_lints` 3.0.0.
* The example tests the greeting with `FakeClockService` and shows the error of a member not given.

## 3.0.0

### Breaking changes

* `PreferenceObject` and `PreferenceObjectOrNull` no longer take `toJson` and `fromJson`. The model writes its own JSON, with `@Json()` of `fiber_json`, and the build registers its `fromJson(Object? json)` and its `toJson()` in `FiberServices.initialize()`, before the preferences load.
* A model without a `fromJson(Object? json)` and a `toJson()`, or a private one, stops the build with the declaration to write.
* Reading or writing such a preference before its model is registered throws a `PreferenceCodecMissingError` that names the key and the type, instead of reading the default value.

### Migration

Before:

```dart
final PreferenceObject<Cost> _budget = PreferenceObject(
  key: 'budget',
  defaultValue: const Cost(minorUnits: 5000, currencyCode: 'EUR'),
  toJson: (cost) => cost.toJson(),
  fromJson: (json) => Cost.fromJson(json as Map<String, Object?>),
);
```

After:

```dart
@Json()
final class Cost {
  final int minorUnits;
  final String currencyCode;

  const Cost({required this.minorUnits, required this.currencyCode});

  factory Cost.fromJson(Object? json) => _$CostFromJson(json);

  Map<String, Object?> toJson() => _$CostToJson(this);
}

final PreferenceObject<Cost> _budget = PreferenceObject(
  key: 'budget',
  defaultValue: const Cost(minorUnits: 5000, currencyCode: 'EUR'),
);
```

Then run `dart run build_runner build`. A test that loads the preferences alone, without `FiberServices.initialize()` or `FiberServices.startForTest()`, starts the services with `FiberServices.startForTest()` instead.

### Other changes

* The example keeps a `TapGoal` model in a `PreferenceObject`.
* The platform bridges are generated with `pigeon` 31.1.0.

## 2.1.1

* `lints.yaml` turns on `fiber_services_lints` 2.0.0, which follows the services without `dispose()` and reports a service that only starts something in its `init()`: an `@Initialize()` function does that.
* `core_lints.yaml` turns off `cancel_subscriptions` and `close_sinks`: a service lives as long as the app, so nothing cancels its subscriptions or closes its stream controllers.
* Requires `fiber_services_lints` 2.0.0.

## 2.1.0

* `FiberServices.startForTest()` is generated next to `FiberServices.initialize()`: the one line that starts the services of a package in memory for a test and resets them at its end. Give it `tester:` in a widget test, and the start and the reset run on the real clock. The generated file imports `flutter_test` for it; tree shaking leaves it out of the built app, whose size does not change.
* `FiberServicesTestBed.start()` takes an optional `tester`.
* `DeviceNetwork.testWifi`, `DeviceNetwork.testCellular` and `DeviceNetwork.testCaptive` are networks for tests, and `Daemon.instance.debugNetwork(network)` makes the device report one alone, until `FiberServices.reset()`.
* `Logan.logs.messagesOfCurrentRun` gives the messages logged in the test, oldest first, and `Analytika.events.namesOfCurrentSession` the names of the events it tracked, in order. Both come with `package:fiber_services/testing.dart`.
* `openInMemoryDatabase()` no longer imports the native SQLite, so a web app that imports the generated file still builds.
* The example starts its services with `FiberServices.startForTest()`.
* The documentation of `ServiceImpl` keeps a subscription started once in `init()` in no field, and keeps a field only for one that starts again, cancelled and emptied first.
* Requires `fiber_services_lints` 1.5.0.

## 2.0.0

### Breaking changes

* `ServiceImpl` has no `dispose()` anymore. A service is a singleton that lives as long as the app: what it opens in its `init()`, such as a subscription, a timer or its tables, stays open until the app is killed, and nothing closes it. Migration: delete the `dispose()` of your services, and the `close<Field>()` and `cancelSubscriptions()` methods it called; the resources live as long as the app.
* `Services.dispose()` and `FiberServices.dispose()` are now `Services.reset()` and `FiberServices.reset()`, both `@visibleForTesting`. They forget the services without calling anything on them, so that the next test starts from scratch. `FiberServices.reset()` still stops the jobs, the preferences, the analytics and the logs, then forgets what the device reported (`Daemon.instance.debugReset()`) and closes the database with the leases the services still hold (`Database.reset()` of `fiber_database` 1.1.0), so that a test never reads the data of the one before.
* A service that holds a `Timer` or a socket is replaced by a fake in the tests, with `Services.register<T>(service: fake)`: the reset does not stop them.
* `Services.register<T>()` no longer takes a `dispose`, and `FiberServicesTestBed.start()` takes `reset:` instead of `dispose:` (`FiberServicesReset` replaces `FiberServicesDispose`).
* `ServiceImpl` is an `abstract base class`: a service extends it, and can no longer implement it.
* `init()` returns `FutureOr<void>`: a service with nothing to await writes `void init()`.
* The build stops, with the declaration to write, on a service that implements no contract, one that implements more than one, one whose contract is not an `abstract interface class`, and one that does not extend `ServiceImpl` itself.
* The build stops on a constructor parameter that is not a required `this._name` of a service: optional parameters, default values and values that are not services go into a private constant of the file of the service.
* The build stops on the key of a preference that is not a string literal, or not in snake_case (with an optional `init.` prefix). The keys of the preferences declared in a `part` are read too, and two preferences of the package under the same key stop the build with both places named.
* `package:fiber_services/testing.dart` exports `Logan` (fiber_log 2.0.0) in place of `Log`, and the `@Log` annotation replaces `@LogMessages`.
* `Preference.toObservable()` is now `observable()`, like fiber_observable 2.0.0; `fiber_services.dart` re-exports fiber_observable 2.0.0, where `toObservable()` is `observable()`.

### Other changes

* `ServiceNotRegistrableError` gives the right form, `Services.register<NetworkService>(service: fake)`.
* `package:fiber_services/lints.yaml` turns off `public_member_api_docs`: the contract of a service carries its documentation.
* `package:fiber_services/core_lints.yaml` reports typed closure parameters (`avoid_types_on_closure_parameters`) as a warning.
* `package:fiber_services/lints.yaml` turns on `fiber_services_lints` 1.4.0.
* The README installs the package from pub.dev.
* Requires `fiber_database` 1.1.0, `fiber_log` 2.0.0, `fiber_observable` 2.0.0, `fiber_services_analytika` 1.0.2, `fiber_services_network_media` 1.0.1, `fiber_services_lints` 1.4.0 and `fiber_lint` 1.2.6, their latest versions.

## 1.1.1

* `package:fiber_services/lints.yaml` turns on `fiber_services_lints` 1.1.0, whose new rules keep `lib/init.dart` to its `@Initialize()` functions and their preferences, the logs to typed messages, the constants and the enums of a service private to its file, and a service to the start order of its dependencies.
* `lints.yaml` no longer turns on:
  * `avoid_positional_boolean_parameters`;
  * `avoid_print`, which `use_log` already covers;
  * `use_setters_to_change_properties`, which reports the `set<Field>` methods the extension of a service is meant to have;
  * `one_member_abstracts`, which reports a contract or a `@LogMessages` group with a single member.
* Requires `fiber_lint` 1.2.2.

## 1.1.0

* Adds `@Initialize()`, for the public top-level functions of `lib/init.dart` that take no parameter and return `void` or `Future<void>`. The generated `Services.initialize()` calls them first, in the order of the file and one after the other, awaiting each `Future`, before it creates any service. They run once the database, the logs and the preferences are ready, so they can read and write preferences, `lib/init.dart` declaring its own, and read the constants of a `.env` file. When one throws, the start stops with its error, as when the `init()` of a service throws.
* The build stops, with a message that says what to change, on an `@Initialize` outside of `lib/init.dart` or on something else than a top-level function, and on a function that is private, generic, has a parameter, is a generator, returns `void` from an `async` body, or returns anything else than `void` or `Future<void>`.
* The build stops when two preferences of the package are kept under the same key, naming the file and the line of both: each one would read and overwrite the value of the other.
* Without `lib/init.dart`, or without an annotated function in it, `lib/gen/services.g.dart` is the same as before. A package with `@Initialize` functions and no service gets the file too.

## 1.0.2

* The docs of `fiber_services.dart` and of the generated `FiberServices` start the app with `AppRoot`, the name `fiber_app` 2.0.0 gives the root of an app.

## 1.0.1

* Raises the constraints of the dependencies to their latest versions: `fiber_database` 1.0.1, `fiber_env` 1.0.1, `fiber_json` 1.1.1, `fiber_lint` 1.0.2, `fiber_log` 1.1.1, `fiber_observable` 1.0.1, `fiber_parity` 1.0.1, `fiber_services_lints` 1.0.1 (also in the plugin of `lints.yaml`), `analyzer` 14.8, `build_runner` 2.17.2, `clock`, `dart_style`, `glob`, `meta`, `material_ui` and `sqlite3`.
* The native bridges are generated by `pigeon` 31.

## 1.0.0

* Provides `@Service` and `ServiceImpl`: a service is a class with an `init()` and a `dispose()`, and the `log`, `analytika` and `daemon` getters.
* Declares the builder `fiber_services|log`, which writes the part of each `@LogMessages` group of a services package in `lib/gen/log/`, in the tree of `lib/src/` (`lib/src/tasks/task_service.dart` gets `lib/gen/log/tasks/task_service.g.dart`), so that a service writes `log.tasks.loaded(count: 3)` with its `log`, which keeps `info`, `error` and the other writings of `LogWriter`.
* Generates `Services` and `FiberServices` into `lib/gen/services.g.dart` of the services package, with one getter per service grouped by folder, the services created after the ones their constructor needs, and the independent `init()` run at the same time.
* Supports the `lazy`, `order`, `internal` and `name` options of `@Service`, and stops the build with a message on a missing service, a cycle or a misused option.
* Adds `FiberServices.initialize`, which opens the encrypted database, starts `Log`, the preferences and the job queue, gives `Analytika` the device, creates the services, then lets the jobs run, with the `log` and `jobs` options. The analytics start when a service calls `Analytika.initialize()` in its `init()`.
* Adds `FiberServices.dispose`, which stops the jobs, then releases the services, the preferences, `Analytika` when a service started it, and `Log`, and `FiberServices.isInitialized` and `Services.isInitialized`, both an `Observable<bool>`.
* Adds `Services.register` and `Services.dispose`, which put a fake behind the getter of a service in a test.
* Throws a `ServiceSetupError`, such as `ServicesNotInitializedError` or `ServiceNotRegistrableError`, with what to write, on a mistake of setup at run time.
* Provides `Daemon`, the device read by the native code of the plugin on Android, iOS, macOS, Windows and Linux, and by the browser on the web: network, battery, memory, window, storage, thermal state, accessibility settings and more, each part an `Observable` that reads the device only while it is followed.
* Provides the typed preferences, such as `PreferenceBoolean`, `PreferenceInt`, `PreferenceString`, `PreferenceDateTime`, `PreferenceEnumeration` and `PreferenceObject`, each with an `OrNull` variant and an `isEncrypted` option, kept in the encrypted database and loaded before the first `init()`.
* Provides `Jobs`, a persistent queue of `JobTask`s marked `@Job`, with retries, requirements, dependencies, unique keys, periodic jobs (`@Job('name', every: ...)`), and `@Job.background` tasks run in worker isolates.
* Generates the registry of the `@Job` tasks into `lib/gen/jobs.g.dart`, which `FiberServices.initialize` starts the queue with.
* Generates the typed tables of the `@Table` models into `lib/gen/database/tables.g.dart`, with their history in `lib/gen/database/schema.g.dart`.
* Generates the `fromJson` and `toJson` of the `@Json` models into a part under `lib/gen/json/`, in the same tree as `lib/`.
* Exports `@Env` and `@EnvKey` of `fiber_env`, and declares the builder `fiber_services|env`, which writes the values of the `.env` file of each `@Env` class of a services package as typed constants in `lib/gen/env/`.
* Re-exports `fiber_log`, `fiber_database` with the `sqlite3` types it hands out (without `Row`), `fiber_json`, `fiber_services_analytika`, `fiber_services_network_media`, `fiber_observable` and `fiber_parity`, so a service imports `package:fiber_services/fiber_services.dart` alone.
* Adds the `dart run fiber_services:build` and `dart run fiber_services:watch` commands, which run the builders without `build_runner` in the services package.
* Adds the `dart run fiber_services:fix` command, which applies the quick fixes of the lint rules to the services package or to the files and folders given.
* Ships `lib/lints.yaml`, which a services package includes to turn on the lint rules of the repository and the `fiber_services_lints` analyzer plugin.
* Adds `package:fiber_services/testing.dart`, which exports `flutter_test`, `FiberServicesTestBed`, `openInMemoryDatabase`, `MemoryPreferencesStorage`, `MemoryKeyStore`, `LogDeviceSource`, `AnalytikaDeviceSource`, `Log`, `Analytika`, `Daemon` and the values `Daemon.instance.debugOverride` takes, and `startJobsForTest`, `JobsTestClock` and `FakeJobRequirements` for the queue.
* Adds `FiberServicesTestBed.start`, which runs the generated `FiberServices.initialize` on a database and a key store in memory and no device, and releases everything at the end of the test.
* Adds `Preference.toObservable()`, a view of a preference that can only be read, which a service returns through its contract so that the app cannot cast it back and change it.
* Turns on `avoid_positional_boolean_parameters` in `package:fiber_services/lints.yaml`, so that a services package writes `setDoneShown({required bool isShown})`.
* Names every boolean with `is` in the affirmative, as `boolean_name_is` asks: `@Service(isLazy:, isInternal:)`, `isEncrypted:` on every preference, `PreferenceBoolean(isOnByDefault:)`, `PreferenceNullable.isSet`, `DeviceState.isDataSaverOn` and `isHdrOn`, `DeviceBattery.isBatteryPresent`, `DeviceAccess.isNotificationEnabled` and `isPasscodeSet`, `DeviceHardware.isHapticsSupported`, `DevicePeripherals.isKeyboardConnected`, `isMouseConnected` and `isGamepadConnected`, `FakeJobRequirements(isMet:)` and `isPaused:` of the jobs.
* Requires `build` 5 and `build_runner` 2.17. A project that pins `build` 4 or `build_runner` 2.16 must upgrade them.
