# fiber_services

The services side of a Fiber app in one dependency: services created from your `@Service` classes, typed preferences, a persistent job queue, the device, and the commands and test doubles that go with them.

`fiber_services` is the only dependency of the services package of a Fiber project. The Flutter app never imports it: it depends on [fiber_app](../app/README.md) and reads your services through your services package. The jobs run only while the app is open, and on the web the database and the encrypted preferences are kept unencrypted.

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

## Documentation

The [fiber_services documentation](https://docs.page/d-fiber/fiber_flutter/services) covers the setup, the device, the preferences, the jobs, the tests and the FAQ, and the [service_core guide](https://docs.page/d-fiber/fiber_flutter/services/service-core) details each part.

For maintainers, [fiber_services internals](https://docs.page/d-fiber/fiber_flutter/contributing/services/fiber-services) describes how the package is built. The changes are in [CHANGELOG.md](CHANGELOG.md).
