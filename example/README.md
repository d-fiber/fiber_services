# fiber_services example

A Flutter app with three small services, four preferences, a page of the device, a page of jobs and a page of preferences. It shows:

- `ClockServiceImpl`, read as `Services.clock`: it starts a timer in `init()` and stops it in `dispose()`;
- `GreetingServiceImpl`, read as `Services.greeting`: it asks for the `ClockService` in its constructor, so the builder creates it after the clock. It is `lazy`, created the first time the getter is read;
- `LaunchCounterServiceImpl`, read as `Services.stats.launchCounter`: its file is in `lib/src/stats/`, so its getter sits in the `stats` group. Its `init()` counts the launch in a preference;
- `AppPreferences`: a nullable `String` (the name), a `bool` (excited), an enum (the theme) and an `int` (the launch count), read with `.value`, written with `set`, `toggle`, `next` or `increment`, and followed with `.stream`;
- `DeviceStatePage`, opened with the Device button, which uses `Daemon` in its two ways. It **watches** the network, the battery and the thermal state: each line takes the part as an `Observable`, shows its last value known (`value`) at once and follows `stream`, so it changes when you unplug the charger or switch off the Wi-Fi. It **reads** the app and the hardware once with `part.read()`, and again when you tap the refresh button;
- `JobsPage`, opened with the Jobs button, which enqueues jobs and follows how many are pending and done. `CountJob` (`lib/src/jobs/count_job.dart`) is a `@Job('count')` task with an `int` and two `bool` fields: it counts in steps, reports its progress with `context.progress`, stops early when `context.isCancelled`, and throws on its first attempt when asked to. Its `unique` and `retry` getters read its fields, so the task says how it runs and the page only enqueues it. `HashJob` (`lib/src/jobs/hash_job.dart`) is a `@Job.background('hash')` task that hashes a few megabytes in a worker isolate, so the page keeps drawing while it computes. The five buttons go from the simplest use to the advanced ones: a plain `Jobs.enqueue`, one whose task gives a `unique` key (a second tap gives back the same job), one whose first attempt fails and is tried again after the `RetryPolicy` of its task, one due ten seconds later with `runAt`, and the hash in the background. The counts follow `Jobs.pending.count.stream` and `Jobs.done.count.stream`;
- `PreferencesPage`, opened with the Preferences button, with the preferences of `PagePreferences` (`lib/src/preferences/page_preferences.dart`): a `PreferenceInt` that never goes below zero, counted by the Tap button with `update()`, and a `PreferenceStringOrNull` kept encrypted with `encrypted: true`, the nickname typed in its field. Each value is followed with a `StreamBuilder` on its `stream`. Its theme button writes the `theme` of `AppPreferences`, so the whole app follows it, and `Preferences.store.clear()` forgets every preference of the app.

A line of the device page says "waiting" until its part has a first value. A part your platform does not report stays that way: the battery on the web, the thermal state on a desktop or the web. A value reported only on some systems reads as unknown elsewhere, like the kind of network, which only the phones report.

`lib/gen/services.g.dart` and `lib/gen/jobs.g.dart` are generated and checked in, so you can read what the builders write: the services, and the registry that lets the queue save each task and build it back. `FiberServices.initialize()` hands that registry to the queue, so `main` starts nothing more. After you change a service or a task, write them again:

```sh
dart run build_runner build
```

## Run the tests

```sh
flutter pub get
flutter test
```

The tests load the preferences in memory and call `Services.initialize()`, without the database. The test of the device page replaces the device with `Daemon.instance.debugOverride` and checks what the page shows. The test of the preferences page keeps the preferences in a `MemoryPreferencesStorage`, and the key of the encrypted nickname in a `MemoryKeyStore`. The test of the jobs page starts the queue with `startJobsForTest` of `package:fiber_services/testing.dart` and taps each button once. The background job runs in real time, so its test lets real time pass with `tester.runAsync` and pumps until the count shows it.

The integration test reads and watches the real device, on a phone, a simulator or the desktop:

```sh
flutter test integration_test
```

The native unit tests of iOS and macOS are in `ios/RunnerTests/` and `macos/RunnerTests/`, and run from Xcode.

## Run the app

The example has the folders of Android, iOS, macOS, Windows and Linux, so from this folder:

```sh
flutter run
```

Pick a device with `-d`, for example `-d macos`. Type a name, flip the switch and tap the theme button: everything is a preference, so it is still there at the next launch, and the launch count goes up by one. Tap Device to see the device, Jobs to enqueue jobs (a job left pending when you quit runs at the next launch), and Preferences to count taps and keep an encrypted nickname.
