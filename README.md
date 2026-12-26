<h1 align="center">fiber_services</h1>

<p align="center">
  <strong>The services side of a Fiber app in one dependency.</strong>
</p>

<p align="center">
  <a href="https://github.com/d-fiber/fiber_services/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_services/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/d-fiber/fiber_services/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://github.com/d-fiber/fiber_services/tree/main/example">Example</a> |
  <a href="https://github.com/d-fiber/fiber_services/blob/main/CHANGELOG.md">Changelog</a> |
  <a href="https://github.com/d-fiber/fiber_app">fiber_app</a>
</p>

Services created from your `@Service` classes, typed preferences, a persistent job queue, the device, and the commands and test doubles that go with them. `fiber_services` is the only dependency of the services package of a Fiber project. The Flutter app never imports it: it depends on [fiber_app](https://github.com/d-fiber/fiber_app) and reads your services through your services package.

|             | Android | iOS   | Linux | macOS  | Web | Windows |
|-------------|---------|-------|-------|--------|-----|---------|
| **Support** | SDK 24+ | 13.0+ | Any   | 10.15+ | Any | Any     |

## Features

- **Services in order.** Each `@Service` class is created after the services its constructor needs, and reached through one typed getter.
- **Setup before the services.** The `@Initialize()` functions of `lib/init.dart` run first, in order, once the logs and the preferences are ready.
- **Typed preferences.** Booleans, numbers, texts, dates, enums and objects, each with a nullable variant, encrypted when you ask.
- **A persistent job queue.** `@Job` tasks with retries, requirements, dependencies, unique keys, periodic runs, background isolates and system wakes, which a service adds through `jobs`: `jobs.backup.uploadBackup.add(task: UploadBackup(name))`.
- **Events between services.** An `@Event` class is sent by the service of its file and listened to by any other, in memory and in order: `events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId))`.
- **Typed analytics.** An `@Analytics` group lists the events of a service, each a `@Track()` method, which the service sends and counts through `analytika`: `analytika.payment.succeeded(amountCents: 1200)`, `analytika.payment.succeeded.count`. A test reads what was sent with `Services.analytika.payment.succeeded.sent`.
- **The device.** Network, battery, memory, window, storage, thermal state and accessibility settings, read by native code on each platform.
- **Tests in memory.** `FiberServices.startForTest()` starts everything on an in-memory database and key store in one line, and `Services.register` puts a fake behind a service.

## Installation

Add `fiber_services` from pub.dev to the services package of the project, next to the `fiber_app` of its apps:

```sh
flutter pub add fiber_services
```

The `analysis_options.yaml` of the services package turns on the rules of [fiber_services_lints](https://pub.dev/packages/fiber_services_lints):

```yaml
include: package:fiber_services/lints.yaml
```

## Quick start

```dart
import 'package:fiber_services/fiber_services.dart';

abstract interface class GreetingService {
  String greet(String name);
}

@Service()
final class GreetingServiceImpl extends ServiceImpl implements GreetingService {
  final PreferenceStringOrNull _lastName = PreferenceStringOrNull('last_name');

  @override
  Future<void> initialize() async => _lastName.set(_lastName.value ?? 'world');

  @override
  String greet(String name) => 'Hello, $name';
}
```

A service sets itself up in `initialize()`, which the services run once, in order, and reads `isInitialized` to know it is ready. A service that is read before it is set up throws a `NotInitializedError`.

`dart run fiber_services:build` writes `FiberServices` and `Services`, through which the app reads the service. On Android and iOS, the system wakes the app for its background jobs, `@Job(name: 'x', isBackground: true)`, even closed; elsewhere the jobs run while the app is open. iOS needs one line in `AppDelegate` and two keys in `Info.plist`, which `dart run fiber_services:fix` adds. On the web the database and the encrypted preferences are kept unencrypted.

## Documentation

- [Example](https://github.com/d-fiber/fiber_services/tree/main/example) for three small services, a few preferences, the device, a few jobs and a page of preferences.
- [Changelog](https://github.com/d-fiber/fiber_services/blob/main/CHANGELOG.md) for everything the package offers and the changes of each version.

## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_services/blob/main/LICENSE).
