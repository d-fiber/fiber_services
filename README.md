# fiber_services

[![CI](https://github.com/d-fiber/fiber_services/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_services/actions/workflows/ci.yml)

The services side of a Fiber app in one dependency: services created from your `@Service` classes, typed preferences, a persistent job queue, the device, and the commands and test doubles that go with them.

`fiber_services` is the only dependency of the services package of a Fiber project. The Flutter app never imports it: it depends on [fiber_app](https://github.com/d-fiber/fiber_app) and reads your services through your services package. The jobs run only while the app is open, and on the web the database and the encrypted preferences are kept unencrypted.

|             | Android | iOS   | Linux | macOS  | Web | Windows |
|-------------|---------|-------|-------|--------|-----|---------|
| **Support** | SDK 24+ | 13.0+ | Any   | 10.15+ | Any | Any     |

## Usage

```dart
import 'package:fiber_services/fiber_services.dart';

abstract interface class GreetingService {
  String greet(String name);
}

@Service()
final class GreetingServiceImpl extends ServiceImpl implements GreetingService {
  @override
  String greet(String name) => 'Hello, $name';
}
```

`dart run fiber_services:build` writes `FiberServices` and `Services`, through which the app reads the service.

The `analysis_options.yaml` of your services package turns on the rules of [fiber_services_lints](https://pub.dev/packages/fiber_services_lints):

```yaml
include: package:fiber_services/lints.yaml
```

The [example](https://github.com/d-fiber/fiber_services/tree/main/example) shows three small services, a few preferences, the device, a few jobs and a page of preferences. The changes are in [CHANGELOG.md](https://github.com/d-fiber/fiber_services/blob/main/CHANGELOG.md).
