# fiber_services internals

For the people who change this package: where each part lives, how the native code and the generators are organised, and what the CI checks. The [README](../README.md) and the docs site are for the people who use it.

## How the code is organized

`lib/` has three libraries and no code of its own:

| Library | What it exports |
| --- | --- |
| `fiber_services.dart` | Everything a service uses: the code of `lib/src` and the re-exported packages. |
| `testing.dart` | The test kit of `lib/src/testing`, `flutter_test`, and the few runtime names a test of the app needs. |
| `builder.dart` | The builders of the services and of the jobs, for `build.yaml`. |

`lib/src` holds one folder per family, the way `packages/flutter/lib/src` of Flutter has `widgets`, `material` and `services`. Inside a family, the folders say what their files are, such as `models/`, `errors/`, `sources/` and `annotations/`, or which part of the family they hold. No folder is deeper than three levels under `lib/src`:

```
lib/src/
  service/       @Service and ServiceImpl, scope/ (what the generated Services runs on), startup/, errors/
  device/        Daemon: models/ (one folder per family of parts), follow/, hub/, sources/, network/,
                 adapters/ (the device handed to log, analytika and the jobs), native/, web/
  jobs/          the queue: annotations/ (@Job), task/, models/, errors/, options/, engine/, host/,
                 worker/, store/, read/, registry/, requirement/, clock/, log/
  preferences/   Preferences: preference/ (numbers/, text/, time/), codecs/, store/, storage/,
                 database/, encryption/, errors/
  testing/       the test kit that lib/testing.dart exports, with jobs/ for the queue
  tooling/       what only runs at build time: services/ and jobs/ (the builders), build/ (the commands)
```

`tooling` uses `dart:io` and the analyzer, so no other family imports it: an app never ships the code of a builder or of a command. The annotations an app writes, `@Service` and `@Job`, stay with the code that reads them at run time, in `service` and `jobs`.

Every generated file of the package is in `lib/gen/`, away from the code written by hand. No library exports them: `lib/src` imports them.

```
lib/gen/
  database/          jobs.tables.g.dart, jobs.schema.g.dart,
                     preferences.tables.g.dart, preferences.schema.g.dart
  bridge/daemon/     <part>.g.dart, the Dart side of each contract of pigeons/daemon/
```

`test/src` follows the tree of `lib/src`, file by file. `test/scenarios` covers whole paths (the start of the services, the builders, the daemon, the jobs, the preferences), and `test/support` holds their fakes.

## The generators

`build.yaml` declares seven builders, all with `auto_apply: dependents`, so a services package gets them by depending on `fiber_services`:

| Builder | Writes | Runs before |
| --- | --- | --- |
| `fiber_services|tables` | `lib/gen/database/tables.g.dart` and `schema.g.dart`, from `package:fiber_database/builder.dart` | `services` |
| `fiber_services|json` | `lib/gen/json/<path>.g.dart` for each file of `@Json` models, from `package:fiber_json/builder.dart` | `services` |
| `fiber_services|log` | `lib/gen/log/<path>.g.dart` for each file of `@LogMessages` groups, from `package:fiber_log/builder.dart` | `services` |
| `fiber_services|env` | `lib/gen/env/<path>.g.dart` for each file of `@Env` classes, with the values of their `.env` file, from `package:fiber_env/builder.dart` | `services` |
| `fiber_services|jobs` | `lib/gen/jobs.g.dart`, only when the package has a `@Job` | `locator` |
| `fiber_services|services` | one `.service.json` per file, in the build cache | `locator` |
| `fiber_services|locator` | `lib/gen/services.g.dart`, from every `.service.json` | |

`services` reads each `@Service` class into a `.service.json`, and `locator` reads them all, checks the graph and writes `Services` and `FiberServices`. Both live in `lib/src/tooling/services/` (`reading/`, `graph/`, `models/`, `writing/`); the jobs builder in `lib/src/tooling/jobs/`, with the same folders. `dart run fiber_services:build` and `watch` run build_runner from inside `fiber_services` (`lib/src/tooling/build/`), so a services package does not list it.

For `fiber_services` itself, `fiber_json:json`, `fiber_log:log` and `fiber_env:env` are off, since the package has no `@Json` model, `@LogMessages` group or `@Env` class, and `fiber_database:tables` gets the modules `jobs` (`lib/src/jobs/`) and `preferences` (`lib/src/preferences/`), which write the four files of `lib/gen/database/`. The schema files are the history of the tables of a device: never edit them by hand.

## Native code

`fiber_services` is the one Flutter plugin of Fiber. Its native code and its Pigeon contracts are grouped by feature. Today there is one group, `daemon`, which reads the device. A new group, such as `camera`, sits next to it with the same shape, and never touches the daemon:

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

Flutter registers one plugin class per platform, `FiberServicesPlugin` (`FiberServicesPluginCApi` on Windows), which only starts each group: today `DaemonPlugin`. The C and C++ files include each other from the root of their platform, as `#include "daemon/parts/battery/battery_bridge.h"`, so two groups may both have a `core/`. The Pigeon channels are named `dev.flutter.pigeon.daemon.*`. The Swift unit tests are in `ios/RunnerTests/` and `macos/RunnerTests/` of the [example](../example), whose `integration_test/` reads the real device on each platform.

To add a group, `camera` here:

1. Write its contracts in `pigeons/camera/`, with the paths of the group: `lib/gen/bridge/camera/`, `android/src/main/kotlin/dev/caleb/camera/bridge/` (package `dev.caleb.camera.bridge`), `darwin/fiber_services/Sources/fiber_services/camera/bridge/`, `windows/camera/bridge/` and `linux/camera/bridge/`.
2. Run `dart run tool/generate_bridge.dart`: it finds every folder of `pigeons/` by itself. Never edit a generated bridge by hand.
3. Write its native code in the `camera` folder of each platform, with a `CameraPlugin` that sets its bridges up. Add its sources to `linux/CMakeLists.txt` and `windows/CMakeLists.txt`, and its C++ tests to `linux/camera/test/` and `windows/camera/test/`.
4. Start it from the plugin of each platform, next to the daemon: in `FiberServicesPlugin.kt` and `FiberServicesPlugin.swift`, keep it next to `daemon` and forward the attach and the detach to it; in `fiber_services_plugin.cc` and `fiber_services_plugin_c_api.cpp`, call its register function after the one of the daemon.

[Daemon](https://docs.page/d-fiber/fiber_flutter/services/service-core#daemon) describes how a part of the device is written on the Dart side.

## The lints package

The analyzer plugin is the package [fiber_services_lints](../lints/README.md), nested in `lints/`. It is a package of its own because the analysis server compiles a plugin with `dart compile`, which refuses Flutter and any package with build hooks, and `fiber_services` needs both. `lib/lints.yaml` turns it on with a `path:`, and `bin/fix.dart` applies its fixes. Its own [internals](../lints/doc/internals.md) say where a rule goes.

## What the CI checks

From `tool/ci` at the root of the repository:

- `dart run bin/check_services_sources.dart` fails on a folder of `lib/src` outside these families, on a folder deeper than three levels, on a runtime file that imports `tooling`, and on a generated `.g.dart` outside `lib/gen/`.
- `dart run bin/check_native_plugins.dart` fails when a package other than `fiber_services` declares platforms under `flutter: plugin:`.
- `dart run bin/check_analyzer_plugins.dart` fails as soon as `fiber_services_lints` reaches Flutter or a package with build hooks, even through another package.
- The native test matrix finds the C++ tests in the `test/` folder of each group.
