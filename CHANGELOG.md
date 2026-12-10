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
* Provides the typed preferences, such as `PreferenceBoolean`, `PreferenceInt`, `PreferenceString`, `PreferenceDateTime`, `PreferenceEnumeration` and `PreferenceObject`, each with an `OrNull` variant and an `encrypted` option, kept in the encrypted database and loaded before the first `init()`.
* Provides `Jobs`, a persistent queue of `JobTask`s marked `@Job`, with retries, requirements, dependencies, unique keys, periodic jobs (`@Job('name', every: ...)`), and `@Job.background` tasks run in worker isolates.
* Generates the registry of the `@Job` tasks into `lib/gen/jobs.g.dart`, which `FiberServices.initialize` starts the queue with.
* Generates the typed tables of the `@Table` models into `lib/gen/database/tables.g.dart`, with their history in `lib/gen/database/schema.g.dart`.
* Generates the `fromJson` and `toJson` of the `@Json` models into a part under `lib/gen/json/`, in the same tree as `lib/`.
* Exports `@Env` and `@EnvKey` of `fiber_env`, and declares the builder `fiber_services|env`, which writes the values of the `.env` file of each `@Env` class of a services package as typed constants in `lib/gen/env/`.
* Re-exports `fiber_log`, `fiber_database` with the `sqlite3` types it hands out (without `Row`), `fiber_json`, `fiber_analytika_services`, `fiber_network_media_services`, `fiber_observable` and `fiber_parity`, so a service imports `package:fiber_services/fiber_services.dart` alone.
* Adds the `dart run fiber_services:build` and `dart run fiber_services:watch` commands, which run the builders without `build_runner` in the services package.
* Adds the `dart run fiber_services:fix` command, which applies the quick fixes of the lint rules to the services package or to the files and folders given.
* Ships `lib/lints.yaml`, which a services package includes to turn on the lint rules of the repository and the `fiber_services_lints` analyzer plugin.
* Adds `package:fiber_services/testing.dart`, which exports `flutter_test`, `FiberServicesTestBed`, `openInMemoryDatabase`, `MemoryPreferencesStorage`, `MemoryKeyStore`, `LogDeviceSource`, `AnalytikaDeviceSource`, `Log`, `Analytika`, `Daemon` and the values `Daemon.instance.debugOverride` takes, and `startJobsForTest`, `JobsTestClock` and `FakeJobRequirements` for the queue.
* Adds `FiberServicesTestBed.start`, which runs the generated `FiberServices.initialize` on a database and a key store in memory and no device, and releases everything at the end of the test.
* Adds `Preference.toObservable()`, a view of a preference that can only be read, which a service returns through its contract so that the app cannot cast it back and change it.
* Turns on `avoid_positional_boolean_parameters` and `always_use_package_imports` in `package:fiber_services/lints.yaml`, so that a services package writes `setShowDone({required bool isShown})` and imports its own files as `package:` URIs.
