# service_core

service_core, the core of `fiber_services`, creates the services of your app from their classes. You write each service as a class annotated with `@Service()`, run `dart run fiber_services:build`, and read it from anywhere with a typed getter such as `Services.app.localization`. The builder works out the order the services have to be created in, awaits what they need to prepare, and gives you one call to start everything: `FiberServices.initialize()`.

## Why

Without it, every service is created by hand before `runApp`, in an order you have to keep right each time a constructor changes. Then you write a facade by hand so that the screens can read them, and you remember to dispose of them in the reverse order.

service_core reads your classes instead and writes all of that for you:

- each service gets the other services its constructor asks for;
- a service is always created after the ones it needs, and its `init()` is awaited before anyone reads it;
- the services that do not need one another start at the same time, so the start of the app waits for the slowest of them, not for all of them in a row;
- the getters are grouped like your folders: a service in `lib/src/app/` is read with `Services.app`;
- a mistake in the graph (a missing service, two services that need each other) stops the build with a message that says what to write, instead of crashing at run time.

It also starts what every Fiber app needs before its first frame: the shared database of [database](../../../packages/database/README.md), the logs of [log](../../../packages/core/log/README.md), the analytics of [analytika](../../../packages/shared/analytika/services/README.md), the typed [preferences](#preferences), and the queue of [jobs](#jobs).

## Install

Your services live in their own package, `services/`, next to the app. That package gets service_core through [fiber_services](../README.md), which holds it and re-exports it with log, jobs, database, analytika and observable, declares its builders, runs them for you and gives your tests their doubles. You depend on nothing else. Here is the whole `services/pubspec.yaml`:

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

The `hooks` block selects the encrypted build of the database. Dart reads it only from the root package, so the services package keeps it for its own tests, and the app keeps its own copy for the app.

Your services import one library:

```dart
import 'package:fiber_services/fiber_services.dart';
```

## Usage

### Writing a service

A service is a public class annotated with `@Service()` that extends (or implements) `ServiceImpl`. The usual shape is an interface that the rest of the app reads, and an implementation that the builder creates:

```dart
// lib/src/device/network_service.dart
abstract interface class NetworkService {
  Observable<bool> get isOnline;
}

@Service()
final class NetworkServiceImpl extends ServiceImpl implements NetworkService {
  final ObservableBoolean _isOnline = ObservableBoolean();
  Timer? _timer;

  @override
  Observable<bool> get isOnline => _isOnline.asObservable();

  @override
  Future<void> init() async {
    _isOnline.setTrue();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _isOnline.setTrue(),
    );
  }

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    await _isOnline.close();
  }
}
```

Then run the builder:

```sh
dart run fiber_services:build
```

It writes `lib/gen/services.g.dart`, and you read the service with:

```dart
Services.device.network.isOnline.value;
```

When the package declares `@Job` tasks, the builder of [jobs](#jobs), which `fiber_services` applies before this one, writes `lib/gen/jobs.g.dart`, and the generated `FiberServices.initialize()` hands its registry to the queue. Without `@Job`, the queue starts with no kind of job.

From the class, the builder takes:

- **how to create it**: its public unnamed constructor;
- **the type it is read as**: its abstract superclass, else its only interface, else the class itself (`ServiceImpl` never counts). Here, a `NetworkService`;
- **its getter**: that type without its `Service` suffix, so `network`;
- **its group**: the folder of its file, under `lib`, a first `src` folder skipped. Here, `Services.device`.

A class that is read as itself works too: `PackageInfoService extends ServiceImpl` is read as a `PackageInfoService` with `Services.app.packageInfo`.

### Starting the services

`main` awaits `FiberServices.initialize()` before anything else. The builder generates it next to `Services`, in the same file:

```dart
import 'package:my_app/gen/services.g.dart';

Future<void> main() async {
  await FiberServices.initialize();
  await runApp(app());
}
```

`FiberServices.initialize()` makes sure the Flutter binding exists, opens the shared database, starts `Log` and the preferences together, gives `Analytika` the device, starts the queue of the jobs paused, and then creates your services. So every service can log, read its preferences and enqueue jobs already in its `init()`. The analytics start in the `init()` of the service that calls `Analytika.initialize()`; an event recorded before waits in memory and is written once they start. Once every service is created, the jobs start to run, so that no task reads a service that does not exist yet.

Calling it a second time gives you the future of the first call. If it throws, what it started is released and a later call tries again. If you call it while `FiberServices.dispose()` is still running, it waits for that dispose to finish first.

`FiberServices.dispose()` does the opposite, in the reverse order: the jobs first, so that no task runs on a service being released, then your services, then the preferences, `Analytika` when a service started it, and `Log`. That way a service can still log and read its preferences while it releases. If one of those steps throws, the next ones still run, and the first error is thrown at the end.

`FiberServices.initialize()` also takes `log` (`LogOptions`), `jobs` (`JobsOptions`: how many jobs run at once, the default retry policy, the timeout of an attempt, how long finished jobs are kept, how many worker isolates run the `@Job.background` tasks and what each runs first). The options of the analytics, the retention, the session timeout and the `AnalytikaSender` that sends them to a server you choose, are given to `Analytika.initialize()` in the service that starts them:

```dart
@Service()
final class AnalyticsService extends ServiceImpl {
  @override
  Future<void> init() =>
      Analytika.initialize(retentionDays: 30, sender: BackendSender());
}
```

Remove that line and the analytics record nothing.

### init() and dispose()

`ServiceImpl` gives every service the same two moments of its life.

`init()` runs once, right after the service is created. This is where you read what has to be awaited, add listeners and start timers. Nothing else reads the service before its `init()` completes, so you store the awaited values in `late final` fields and read them later without `await`:

```dart
@Service()
final class PackageInfoService extends ServiceImpl {
  late final String _appName;
  late final String _version;

  @override
  Future<void> init() async {
    _appName = await Future.value('Example');
    _version = await Future.value('1.0.0');
  }

  String get appName => _appName;
  String get version => _version;
}
```

`dispose()` runs on `FiberServices.dispose()` (or `Services.dispose()`). Cancel your timers and subscriptions there and close your observables. The services are released in the reverse order of their creation, so the services you depend on are still there while you release.

You only override the ones you need. The builder does not call an `init()` or a `dispose()` that a service does not override.

### Depending on another service

Ask for another service in your constructor, typed as the type it is read as:

```dart
@Service()
final class ErrorReportingServiceImpl extends ServiceImpl
    implements ErrorReportingService {
  final PackageInfoService _packageInfo;

  const ErrorReportingServiceImpl(this._packageInfo);

  @override
  void log(String message) =>
      log.info(message: message, data: {'version': _packageInfo.version});
}
```

The builder passes the `PackageInfoService` it created, and creates `ErrorReportingServiceImpl` only once `PackageInfoService.init()` completed.

A required parameter whose type is not a service stops the build. An optional one keeps its default value.

### What every service already has

`ServiceImpl` gives each service three getters, so a service needs no extra import or constructor parameter for them:

| Getter | What it is |
|---|---|
| `log` | Writes to the logs of the app: `log.info(message: 'Cart synced.', tag: AppTags.sync)`, or a typed message of a `@LogMessages` group, `log.cart.synced(items: 3)`, which `dart run fiber_services:build` writes in `lib/gen/log/`, in the tree of `lib/src/` (`lib/src/cart/cart_logs.dart` gets `lib/gen/log/cart/cart_logs.g.dart`; see [log messages](../../../packages/core/log/README.md#log-messages)). |
| `analytika` | Records to the analytics: `analytika.track(const CartPaid(items: 3, method: PaymentMethod.card))`. Nothing is recorded until a service calls `Analytika.initialize()`. |
| `daemon` | The device: network, battery, memory, window and the other parts of `Daemon`. |

```dart
Stream<bool> get canSync => daemon.network.stream
    .map((network) => network.isOnline && network.isMetered != true);
```

`daemon` is the only way to the device in a Fiber app. The device is read by the native code of service_core, described in [Daemon](#daemon), and service_core exports the types a service needs to read it (`DeviceNetwork`, `DeviceBattery`, `NetworkKind`, `BatteryState`...). The app has no access to it: a screen that shows the network reads it from a service. Log, the analytics and the jobs do not read the device either: each one declares what it needs of it in an interface of its own (`LogDeviceSource`, `AnalytikaDeviceSource`, `JobRequirements`), and `FiberServices.initialize()` fills them from `Daemon`. A test sets what the device reports with `Daemon.instance.debugOverride`.

### The start order, step by step

You never write the order: the constructors say it. `Services.initialize()` follows three rules:

1. A service is created after the services it needs.
2. The services that do not need one another run their `init()` at the same time, so the start of the app waits for the slowest of them, not for all of them in a row.
3. A service is never readable before its `init()` completed.

With a localization service of `order: -1`, three services that need nothing, and an error reporting that needs the package info, the localization starts alone first, then the three others together, then the error reporting once the package info is ready.

Because independent `init()` calls run together, two services must not count on running one after the other. When they do, for a reason no constructor shows, use `order`.

### @Service options

```dart
const Service({String? name, bool lazy = false, int? order, bool internal = false});
```

**`name`** replaces the getter name taken from the type. It must be lowerCamelCase.

```dart
@Service(name: 'preferences')
final class SharedPreferencesService extends ServiceImpl { ... }

Services.settings.preferences; // rather than Services.settings.sharedPreferences
```

**`lazy: true`** creates the service the first time its getter is read, instead of in `Services.initialize()`. A service that only a few screens use then costs nothing to the start of the app. A getter cannot wait, so a lazy service cannot override `init()`.

```dart
@Service(lazy: true)
final class SynchronizationRequestServiceImpl extends ServiceImpl
    implements SynchronizationRequestService {
  SynchronizationRequestServiceImpl({
    required this._network,
    required this._clock,
  });
  ...
}
```

**`order`** places a service among the services that do not need one another. It is `0` when you leave it out, and smaller runs first: every `init()` of a smaller order completes before any `init()` of a larger order starts. Give `order: -1` to something everybody else counts on, such as the error reporting or the locale:

```dart
@Service(order: -1)
final class LocalizationServiceImpl extends ServiceImpl
    with WidgetsBindingObserver
    implements LocalizationService { ... }
```

`order` never creates a service before one it needs: the build stops if a service has a smaller order than a service it needs.

**`internal: true`** keeps the service out of `Services`. It is still created once, in the right order, given to the services that ask for it, and released, but no screen can read it. Use it for plumbing such as an HTTP client or a clock:

```dart
@Service(internal: true)
final class SystemClockService extends ServiceImpl implements ClockService {
  const SystemClockService();

  @override
  DateTime now() => DateTime.now().toUtc();
}
```

### Folders and the generated facades

The getters of `Services` follow your folders, starting at `lib` and skipping a first `src`:

| File | Getter |
|---|---|
| `lib/src/app/localization_service.dart` | `Services.app.localization` |
| `lib/src/device/network_service.dart` | `Services.device.network` |
| `lib/src/sync/synchronization_request_service.dart` | `Services.sync.synchronizationRequest` |

Each folder becomes a small class (`AppServices`, `DeviceServices`, `SyncServices`) with one getter per service, so your editor completes `Services.app.` with exactly the services of that folder.

To start the groups from another folder, set the `root` option of the collector in your `build.yaml`:

```yaml
targets:
  $default:
    builders:
      fiber_services|services:
        options:
          root: lib/src/features
```

A service outside that root stops the build.

### Reading the preferences

The [preferences](#preferences) of the app are part of service_core: you declare each one once, typed, with its key, and read it anywhere without `await`.

```dart
abstract final class AppPreferences {
  static final PreferenceEnumeration<ThemeMode> theme = PreferenceEnumeration(
    key: 'theme',
    defaultValue: ThemeMode.system,
    values: ThemeMode.values,
  );
}

final theme = AppPreferences.theme.value;
await AppPreferences.theme.set(ThemeMode.dark);
```

A value that may be missing is declared with the `OrNull` class of its type, and a secret, such as a token, with `encrypted: true`: its value is encrypted again with a key of its own before it reaches the encrypted database, so the database inspector or an export of the table only shows ciphertext.

```dart
static final PreferenceStringOrNull refreshToken =
    PreferenceStringOrNull(key: 'refresh_token', encrypted: true);
```

Every preference has the same members, `value`, `stream`, `set`, `update` and `reset` among them. A change that depends on the value now is an `update`, such as `launchCount.update((count) => count + 1)`.

`FiberServices.initialize()` loads them all before the first `init()`, so a service reads its preferences already in its `init()`, and `FiberServices.dispose()` releases them after the services. When an encrypted value cannot be read, such as after its key was lost, the preference reads its default value and `FiberServices.initialize()` writes the `PreferenceEncryptionIssue` to `Log` as a warning, which names the key and never the value. A service reads every preference at once through `Preferences.store`. The types, the errors and the edge cases are in [Preferences](#preferences).

### Testing

**Start everything in memory.** Your tests import `package:fiber_services/testing.dart` next to the main library. `FiberServicesTestBed.start` runs the generated `FiberServices.initialize()` on a database in memory, a key store in memory and no device, and releases everything at the end of the test:

```dart
import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/testing.dart';
import 'package:services/gen/services.g.dart';

void main() {
  test('the launch counter starts at one', () async {
    await FiberServicesTestBed.start(
      initialize: FiberServices.initialize,
      dispose: FiberServices.dispose,
      preferences: MemoryPreferencesStorage(),
    );

    expect(Services.app.launch.launchCount, 1);
  });
}
```

Without `preferences`, the preferences go to the database in memory, which the bed hands back as `bed.database`. A test that calls `FiberServices.initialize()` itself finds every double in `testing.dart`: `openInMemoryDatabase()`, `MemoryKeyStore()`, `MemoryPreferencesStorage()`, `LogDeviceSource.none()` and `AnalytikaDeviceSource.none()`.

**Replace one service with a fake.** `Services.register<T>()` puts your fake in place of the service read as `T`, so the code under test reads it through the very same getter as the app:

```dart
final class _OfflineNetwork implements NetworkService {
  @override
  Observable<bool> get isOnline =>
      const Observable(value: false, stream: Stream.empty());
}

test('a test reads its fake through the same getter', () {
  Services.register<NetworkService>(service: _OfflineNetwork());
  addTearDown(Services.dispose);

  expect(Services.device.network.isOnline.value, isFalse);
});
```

`T` is the type of the getter (`NetworkService`, not `NetworkServiceImpl`). Registering a type no service is read as throws a `ServiceNotRegistrableError`. Internal services can be replaced the same way.

**Create the services alone.** A test that needs the services but not the logs or the analytics loads the preferences first, then calls `Services.initialize()`:

```dart
await Preferences.initialize(
  storage: MemoryPreferencesStorage(),
  keys: MemoryKeyStore(),
);
addTearDown(Preferences.dispose);

await Services.initialize();
```

The `MemoryKeyStore` keeps the key of the encrypted preferences in memory; `FiberServicesTestBed` gives one already.

## Daemon

The device your app runs on, part by part. `Daemon` tells you about the
network, the battery, the window, the storage, the memory, the thermal state
and more, read by native code on Android, iOS, macOS, Windows and Linux, by
the browser on the web, and by Flutter for the accessibility settings. Each
part is an `Observable` that sleeps until someone follows it, so you only pay
for what you use.

```dart
final network = Daemon.instance.network;

network.value;                   // the last value known, or null
network.stream.listen(onChange); // every change, while you listen
await network.read();            // asked to the device, right now
```

### Why

Most apps need a handful of facts about the device: is there internet, is
the battery low, is the window in full screen, is the phone overheating. The usual way
is one plugin per fact, each with its own API, its own setup and its own
observers running all the time, whether a screen needs them or not.

`Daemon` gives you all of them behind one shape. Every part is an
`Observable` and reads the same way (`value`, `stream`, `read()`), and every
part wakes up on its own:
listening to `battery.stream` starts the battery observers, cancelling the
last subscription stops them, and the network, the memory and the rest keep
sleeping. A part nobody follows costs no battery.

There is nothing to set up in `main`. The plugin registers itself, and
`Daemon.instance` is created the first time you touch it.

### Where it lives

`Daemon` is part of service_core: its Dart code is in `lib/src/device/`
of fiber_services, its native code in the `daemon` group of `android/`,
`darwin/`, `windows/` and `linux/`, so fiber_services is the Flutter plugin
of Fiber. A service reads the device
through the `daemon` getter of `ServiceImpl`, with the types that
`fiber_services` exports:

```dart
@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  @override
  Stream<bool> get canSync => daemon.network.stream
      .map((network) => network.isOnline && network.isMetered != true);
}
```

The app has no access to the device: `fiber_app` does not export it, and
the `services_only_import` rule reports an app that imports service_core. A
screen gets what it shows of the device from a service. log, analytika
and jobs do not read the device either: each one declares what it needs in
an interface of its own, which service_core fills when the services start.
The CI of the repository fails when another package declares native code.

### Usage

#### Reading a part once

`read()` asks the device now and gives you a fresh value, or `null` when
the platform does not report that part. It does not wake the part: nothing
keeps watching after the answer.

```dart
final battery = await Daemon.instance.battery.read();
if (battery != null && battery.isLow) {
  postponeUpload();
}
```

`value` gives the last value known without asking the device: the last one
read or followed, or `null` before the first one. It stays as it was once
nobody follows the part, so use `read()` when it must be fresh.

#### Following a part

A new listener of `stream` gets the last known value at once, then every
change. Only changes reach you, an equal value is never sent twice.

```dart
final class SyncService {
  SyncService(this._daemon);

  final Daemon _daemon;

  Stream<bool> get canSync => _daemon.network.stream
      .map((network) => network.isOnline && network.isMetered != true);

  Future<bool> isOnBattery() async =>
      !((await _daemon.battery.read())?.isPluggedIn ?? true);
}

SyncService(Daemon.instance);
```

After nobody followed a part for a while, a new listener first gets the
last value the part knew, then the current one right after.

Two followers of the same part share the work: two services that both
follow the battery cost the same as one.

#### Using a part as an observable

A part is an `Observable<T?>` of the
[observable](../../../packages/core/observable/README.md) package, so it goes wherever one is
expected: a service that reads `value` then follows `stream`, `map`,
`combineWith` or `Combined`.

```dart
final isOnline = Daemon.instance.network.map(
  (network) => network?.isOnline ?? false,
);

final canUpload = Combined.of2(
  a: Daemon.instance.network,
  b: Daemon.instance.battery,
  combine: (a, b) => (a?.isOnline ?? false) && !(b?.isLow ?? false),
);
```

A value made this way follows its parts, and keeps them awake, until you
`close()` it.

#### Listening to events

Some things happen once rather than hold a value: a shake, a change of the
clock, a wake-up from sleep. They are `DaemonEvent`s: a listener only gets
what happens after it subscribed, and the device only watches for them
while someone listens.

```dart
Daemon.instance.shakes.stream.listen((_) => openFeedback());
Daemon.instance.clockChanges.stream.listen((_) => rescheduleReminders());
Daemon.instance.wakes.stream.listen((_) => refreshInbox());
```

#### Following several parts at once

`watch` follows a set of topics and calls you back when one of them changes.
`Daemon.instance.state` then holds every followed part, the others `null`.

```dart
final subscription = Daemon.instance.watch(
  topics: {DaemonTopic.network, DaemonTopic.battery},
  onChange: () => print(Daemon.instance.state?.battery),
);

// Later, when your needs move:
subscription.topics = {DaemonTopic.network};

subscription.cancel();
```

Inside `onChange`, `subscription.changedTopics` tells which of its topics
moved, so you refresh only what changed.

Most services are simpler with a part's `stream`.

### Network

The network part answers three questions: can the app reach the internet,
what kind of link is it, and how fast does it feel.

#### Reachability

`network.reachability` says how far the network reaches:

| Value | Meaning |
| --- | --- |
| `online` | The internet answers, or the system has a link and nothing proved otherwise yet. |
| `degraded` | There is a link, but the internet does not answer well: the check failed, or the requests of the app stall. |
| `captive` | A login page (hotel, airport Wi-Fi) stands between the device and the internet. |
| `waiting` | A link exists but carries nothing yet: the system is still checking it, or has suspended it (a phone call on some cellular networks, a link that needs to connect first). Rare, and short. |
| `offline` | No usable network. |

`network.isOnline` is the shortcut for `reachability == online`, and
`reachability.isUsable` is true for `online` and `degraded`, when it is still
worth trying a request.

```dart
Daemon.instance.network.stream.listen((network) {
  switch (network.reachability) {
    case NetworkReachability.online:
      hideBanner();
    case NetworkReachability.captive:
      showBanner('Sign in to the Wi-Fi to continue');
    case NetworkReachability.degraded:
      showBanner('The connection is slow');
    case NetworkReachability.waiting || NetworkReachability.offline:
      showBanner('You are offline');
  }
});
```

The model is optimistic: a link that comes up is `online` at once, and a
check then confirms it or downgrades it. So the app never starts with a
false "offline" while a check runs. A change is also held back a moment
before it is reported (1.5 seconds before leaving `online`, half a second
otherwise), so a network that flaps for an instant does not flash a banner.

Next to it, `transports` lists every link the network uses (`wifi`,
`cellular`, `ethernet`, `vpn`, `other`), `isMetered` says it is billed by
the amount of data, and `isConstrained` says the user asked to save data
on it (Low Data Mode, Data Saver).

#### Quality

`network.quality` estimates how fast the network is, the way Chrome does:
`effectiveType` (`slow2g`, `twoG`, `threeG`, `fourG`), `httpRtt` and
`downlinkKbps`. Use it to pick an image size or to skip a prefetch:

```dart
final quality = Daemon.instance.network.value?.quality;
final useLowRes = quality?.effectiveType.isSlow ?? false;
```

Until the app reports its own requests, it starts from what the system
knows of the link (Android, Chromium), then from typical values of Wi-Fi or
mobile networks. It is `unknown` offline.

#### Reporting the requests of the app

The system only sees the link. Your app sees whether its requests go
through. Report each request with `network.report()`, from one place such
as an interceptor of your HTTP client. In return:

- the quality is measured on your real requests;
- three requests in a row that time out, are cut, or cannot resolve their
  server mark the network `degraded`, long before the system notices, and
  the platform checks the network again;
- a request that goes through while the system doubts the network tells
  the platform it works.

Reporting costs a few microseconds and sends nothing anywhere. A request to
the device itself (`localhost`) is ignored.

With [dio](https://pub.dev/packages/dio):

```dart
final class NetworkReportInterceptor extends Interceptor {
  static const String _timerKey = 'network_report_timer';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_timerKey] = RequestTimer.start(options.uri);
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final timer = response.requestOptions.extra[_timerKey];
    if (timer is RequestTimer) {
      timer.markFirstByte();
      final bytes = response.data is List<int>
          ? (response.data as List<int>).length
          : int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
      Daemon.instance.network.report(timer.succeeded(bytesReceived: bytes));
    }
    handler.next(response);
  }

  @override
  void onError(DioException error, ErrorInterceptorHandler handler) {
    final timer = error.requestOptions.extra[_timerKey];
    if (timer is RequestTimer) {
      final failure = switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => RequestFailure.timeout,
        DioExceptionType.badResponse => RequestFailure.httpStatus,
        DioExceptionType.badCertificate => RequestFailure.tls,
        _ => RequestFailure.of(error.error ?? error) ?? RequestFailure.connect,
      };
      Daemon.instance.network.report(timer.failed(failure: failure));
    }
    handler.next(error);
  }
}

dio.interceptors.add(NetworkReportInterceptor());
```

With [package:http](https://pub.dev/packages/http):

```dart
final class ReportingClient extends http.BaseClient {
  ReportingClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final timer = RequestTimer.start(request.url);
    try {
      final response = await _inner.send(request);
      timer.markFirstByte();
      var bytes = 0;
      final body = response.stream.map((chunk) {
        bytes += chunk.length;
        return chunk;
      });
      return http.StreamedResponse(
        body.transform(
          StreamTransformer.fromHandlers(
            handleDone: (sink) {
              Daemon.instance.network.report(
                timer.succeeded(bytesReceived: bytes),
              );
              sink.close();
            },
          ),
        ),
        response.statusCode,
        contentLength: response.contentLength,
        request: response.request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase,
      );
    } on Object catch (error) {
      final failure = RequestFailure.of(error) ?? RequestFailure.connect;
      Daemon.instance.network.report(timer.failed(failure: failure));
      rethrow;
    }
  }
}
```

An answer with an error status (404, 500) is a success for the network: the
server answered. Report it as `succeeded`, or as
`failed(failure: RequestFailure.httpStatus)` if you prefer, both count the
same.

#### The check, and your privacy

To tell `online` from `captive` or `degraded`, iOS, macOS, Windows, Linux
and the web load one small address when the network changes, when the app
comes back after 30 seconds or more in the background, and when the
requests of the app stall. It never runs on a timer while online; while it
fails, it runs again after 1 second, doubling up to 10 minutes, and only
while the app is in the foreground. Android trusts the check of the system
and runs none.

By default that address belongs to the platform vendor, or, on the web, is
`version.json` next to the app:

| Platform | Default address |
| --- | --- |
| iOS, macOS | `https://captive.apple.com/hotspot-detect.html` |
| Windows | `http://www.msftconnecttest.com/connecttest.txt`, when Network List Manager is unsure |
| Linux | `http://nmcheck.gnome.org/check_network_status.txt`, when NetworkManager does not check |

On iOS and macOS the address is HTTPS, because App Transport Security
blocks plain HTTP. A login page cannot answer it with a valid
certificate, so a refused certificate on that address means `captive`.
Windows and Linux keep the plain HTTP address of their own system check,
where a login page shows itself by a redirect.

The vendor sees the address of the device. To keep the check within your
own infrastructure, point it to your server. It must answer `204`, or `200`
with an empty body; a redirect or a page with content means `captive`. A
refused certificate on your own address gives no verdict, and the network
stays what the system says:

```dart
Daemon.instance.network.probeUrl = Uri.parse(
  'https://api.example.com/generate_204',
);
```

On macOS, a sandboxed app needs the `com.apple.security.network.client`
entitlement in `DebugProfile.entitlements` and `Release.entitlements` for
the check to get through. On Android, the plugin declares the `INTERNET`
and `ACCESS_NETWORK_STATE` permissions, which merge into the manifest of
your app: the system needs them to check the network again when the
requests of the app stall.

On macOS, an app without a window of its own (a menu bar app, an
accessory app, or one that never showed a window) is in the foreground
unless the Mac sleeps. An app with windows is in the background while it
is hidden, covered or asleep.

#### What each platform uses

| Platform | Link and reachability | Quality prior |
| --- | --- | --- |
| Android | `ConnectivityManager`: validated, captive portal, blocked | link bandwidth of the system |
| iOS, macOS | `NWPathMonitor`, then the check | typical values of the transport |
| Windows | Network List Manager, then the check | typical values of the transport |
| Linux | NetworkManager connectivity, else the check | typical values of the transport |
| Web | `navigator.onLine`, then a `HEAD` of `version.json` | `navigator.connection` on Chromium |

### What each part reports, and where

A value is reported for a family of systems only when it works, with the
same meaning, on every system of that family:

- **mobile**: Android and iOS, both of them;
- **desktop**: macOS, Windows and Linux, all three;
- **web**: the Chromium (Chrome, Edge), Gecko (Firefox) and WebKit
  (Safari) browsers, through standard APIs that are not deprecated and
  never ask for a permission.

Where a part is not reported, its stream never emits, `value` and
`read()` give `null`, and `isSupported` is false, so check it before
waiting for a first value. Where a part is reported but one of its values
is not, that value is `null` in the model.

| Part | Value | Mobile | Desktop | Web |
| --- | --- | :-: | :-: | :-: |
| `network` | `reachability`, `isOnline`, `quality` | yes | yes | yes |
| | `transports` | yes | yes | Chromium |
| | `isMetered`, `isConstrained` | yes | yes | Chromium |
| | `kind` | yes | no | no |
| `battery` | `level`, `state`, `isPowerSaving` | yes | yes | no |
| `storage` | `totalBytes`, `freeBytes` | yes | yes | site quota |
| `memory` | `totalBytes`, `availableBytes`, `pressure` | yes | yes | no |
| `region` | `timeZoneId`, `measurementSystem` | yes | yes | yes |
| `app` | `name`, `packageName`, `version`, `buildNumber` | yes | yes | yes |
| | `isSandboxed`, `isElevated` | no | yes | no |
| `hardware` | `manufacturer`, `model`, `osName`, `osVersion` | yes | yes | no |
| | `hasHaptics` | yes | no | no |
| `accessibility` | `textScale` | yes | no | yes |
| | `isScreenReaderOn`, `isBoldText`, `isHighContrast`, `isReduceMotion`, `isInvertColors` | yes | no | no |
| `thermal` | `ThermalState` | yes (Android 10+) | no | no |
| `audio` | `volume` | yes | no | no |
| `dataSaver` | `bool`: Data Saver, Low Data Mode | yes | no | no |
| `hdr` | `bool`: the screen can show HDR | yes (iOS 16+) | no | no |
| `peripherals` | `hasKeyboard`, `hasMouse`, `hasGamepad` | yes | no | no |
| `access` | `notificationsEnabled`, `hasPasscode` | yes | no | no |
| `window` | `isMaximized`, `isFullscreen`, `isMinimized` | no | yes | no |
| `cpu` | `cores`, `model`, `architecture`, `load` | no | yes | no |

| Event | Mobile | Desktop | Web |
| --- | :-: | :-: | :-: |
| `shakes` | yes | no | no |
| `clockChanges` | yes | no | no |
| `wakes` | no | yes | yes |

On the web, `hardware` is `DeviceHardware.unknown`, and the bold text, the
contrast, the reduced motion, the inverted colors and the screen reader of
`accessibility` are `null`.

A few details worth knowing:

- `network.isOnline` is false behind a Wi-Fi login page and on a
  degraded network. See [Network](#network) for the details.
- `network.isMetered` is the system's own flag: a mobile network, a
  hotspot, or a network the user marked as metered. On iOS and macOS, Low
  Data Mode sets `isConstrained`, not `isMetered`.
- `storage` and `memory` round free space down to 100 MiB, so writing a small
  file is not a change. Storage is read every 60 seconds where the system
  sends no event, and memory every 30 seconds. On Android, iOS and macOS,
  these reads pause while the app is in the background, hidden or asleep.
- `memory.availableBytes` is the memory the app can still use before the
  system steps in: on iOS, what is left before the system stops the app
  (`os_proc_available_memory`); on Android, the available memory above
  the threshold where the system starts stopping apps; on a desktop, what
  the system can still give. It is `null` on the iOS simulator, which sets
  no limit.
- `cpu.load` is measured every 5 seconds while followed. It is `null`
  until the system gave two samples to compare, at least 1 second apart.
- `battery.state` is `notCharging` when the device is plugged in but holds
  its charge (a charge limit, optimized charging, a battery too warm);
  `isPluggedIn` is true then.
- `memory.pressure` is the last warning the system sent (`warning`,
  `critical`), `normal` once it calms down, and `null` where the system
  sends none.
- On the web, `wakes` fires when the browser restores the page from its
  back-forward cache or resumes it after freezing it.
- `app` and `hardware` are read once. No observer ever runs for them.
- `audio` on Android reads the volume again when an output is plugged in or
  removed and when the app comes back to the foreground, not at each press
  of the volume buttons.
- `access` is read again each time the app comes back to the foreground.
  Nothing in it ever shows a permission dialog.

### What is deliberately not reported

`daemon` only ships a value when it is right on every system of its family.
If a value exists on one system only, is a guess on one system, comes from a
deprecated API, means something different from one system to the next, or
could get the app rejected by a store, it is removed rather than shipped
with a warning. So you will not find:

- the screen brightness: iOS only, and the raw setting of Android has no
  fixed range and means nothing under adaptive brightness;
- the proximity sensor: Android only, and turning it on blanks the screen
  on iOS;
- the physical orientation: Android and iOS name the two landscape sides
  the other way round, and each guesses the position from the
  accelerometer with its own thresholds;
- where the sound goes (`AudioOutput`): Android only lists the outputs
  plugged in and guesses the one in use, and only iOS knows AirPlay;
- the background restriction of a phone: it is a battery setting on
  Android, Background App Refresh on iOS, which Low Power Mode also turns
  off;
- the kind of network on a desktop: macOS reads a VPN as the network under
  it, Windows and Linux as the VPN adapter itself. A VPN is no longer a
  kind anywhere, and a network shared over Bluetooth is `other`;
- the session of the user (locked, idle): macOS has no public way to tell
  the lock screen, Linux only knows the idle time on some desktops, and the
  web asks for a permission;
- the peripherals of a desktop: Windows counts every raw keyboard and
  mouse, virtual ones included, Linux guesses them from the input events,
  macOS only sees what its game framework knows;
- the accessibility settings of a desktop: the Flutter engines of macOS,
  Windows and Linux each report a different few of them, none on macOS;
- on the web, the battery and the kind of network: the Battery Status
  API exists in Chromium only, and the Network Information API of Chromium
  is only read as a hint for the transports, the cost and the quality;
- on the web, the system and the device: a page only learns them from the
  user agent and the deprecated `navigator.platform`;
- on the web, the accessibility settings other than the text size: only
  some browsers tell them, through different means;
- a rating of the memory pressure computed from the free memory: each
  system rates it its own way, so `memory.pressure` only relays the
  warnings the system itself sends;
- the ambient light, the mute switch, a stylus, the window position, the
  boot time and the security patch level, removed for the same reasons.

### Edge cases

The scenario tests in `test/scenarios/` push each part, event and bridge
into the corners. Here is what you can count on there.

**When the native side misbehaves.** A part the platform does not have
(no plugin on this desktop, a widget test) reads as `null`, and its events
never fire. The same goes for a platform error. An answer the Dart side
cannot decode (an enum value it does not know, a missing field, a cut
message) also gives `null`, and the error goes to `FlutterError.onError`,
since it means the native code and its bridge disagree. A change message
that cannot be decoded is dropped, and the next good one goes through.

**A call that never answers.** Every call to the native code gives up
after 5 seconds (15 for a network check), and every read or change of what
is watched after 10 seconds. A call that gives up keeps the last value, and
the next changes of what is watched never wait behind it. In debug builds,
a platform error or a call that gives up also goes to
`FlutterError.onError`, so you see it.

**A failed read keeps the last value.** `read()` gives `null` when the
device cannot answer, but `value` keeps what it knew. Only an override can
set a part to `null`.

**The app and the hardware are read once.** If that first read fails, the
platform counts as having no native code until the app restarts.

**Same value, no news.** A part or a `watch` subscription is not told when
the new value equals the last one: a storage that moved by a few bytes, a
time zone sent again after a daylight saving change, the same window state
twice. Events are different: two shakes in a row are two events.

**Events have no memory.** A shake before the first listener, or after the
last one left, is lost. Several listeners share one native observer, and a
listener that cancels while an event is delivered does not keep it from
the others.

**Values out of range are brought back in.** The battery level stays
between 0 and 100. A volume or a load stays between 0 and 1, and one that
is not a number reads as 0. A negative storage or memory
reads as 0, and the free space never exceeds the total. An empty time zone
id means the system did not name one. A missing or odd country code (`und`,
`419`) uses the metric system.

**A sleeping part keeps its last value.** When nobody follows a part
anymore, it keeps the last value it knew in `value`, the thermal state
included, and gives it first to the next listener of `stream`.

**One failure stays one failure.** If the source fails to start or stop a
topic, or a `watch` callback throws, the error goes to
`FlutterError.onError` and everything else carries on: the other
subscribers still get the change, and the next change of what is watched
still applies.

**Lifecycle.** There is nothing to initialize or dispose: `Daemon.instance`
lives as long as the app. A part costs nothing until you touch it: its
object, its native bridge and its receiver of changes are only created
then. After a hot restart, the native observers the previous run left are
stopped before the new run starts its own. Cancelling a subscription twice does nothing the
second time, topics set after a cancel are ignored, and removing an
override that is not there is harmless. Two `read()` calls at the same
time each ask the device. The parts do not sleep on their own when the
app goes to the background: cancel your subscriptions when a screen or a
service goes away.

**On the web.** The battery is never reported, even in a browser that has
the Battery Status API. The Network Information API is read as a hint
where it exists, never as a proof that the internet answers. A browser
without the Storage API, in private browsing, or without a usable quota
reports no storage. The storage and the region are read again when the tab
is shown, and nothing is polled while it is hidden. Offline, the network is
offline and no request is sent. Starting or stopping the observers twice
does nothing more.

### Testing

`Daemon.instance` outlives your tests, so a test replaces what the device
reports with `debugOverride`, and removes the override in its tear-down.
Every part and every subscription then receives the state you gave:

```dart
testWidgets('shows the overridden state of the device', (tester) async {
  Daemon.instance.debugOverride(
    const DeviceState(
      battery: DeviceBattery(
        level: 42,
        state: BatteryState.discharging,
        isPowerSaving: true,
      ),
      app: AppInfo(
        name: 'Demo',
        packageName: 'dev.caleb.demo',
        version: '1.2.3',
        buildNumber: '4',
      ),
      hardware: DeviceHardware(
        manufacturer: 'Google',
        model: 'Pixel 8',
        osName: 'Android',
        osVersion: '14',
      ),
      thermal: ThermalState.fair,
    ),
  );
  addTearDown(() => Daemon.instance.debugOverride(null));

  await tester.pumpWidget(const MaterialApp(home: DeviceStatePage()));
  await tester.pump();

  expect(
    find.text('Battery: discharging, 42 %, power saving: true'),
    findsOneWidget,
  );
});
```

An override is the whole truth while it lasts: a part it leaves `null`
reads `null`. Removing it forgets the values it set and reads the followed
parts from the device again. `debugOverride` does nothing in release
builds.

Between tests sharing `Daemon.instance`, `debugReset()` removes any
override and forgets every value and what the network learnt from
`report()`. A test that builds its own device with `Daemon.withSource`
calls `dispose()` at the end, which ends every stream.

A widget test that lets the real device code run instead of an override
has no plugin behind the channels, and a call nobody answers never ends
there: its timeout stays pending and the test fails. Mock every channel
`daemon` uses with `setMockMessageHandler`, under the prefix
`dev.flutter.pigeon.daemon.`:

- `<Part>HostApi.listen` for each part and event: answer `[null]`, no
  snapshot;
- `<Part>HostApi.read` and `IdentityHostApi.read`: answer a value, or an
  error such as `['unavailable', 'no native code', null]`, read as `null`;
- `LifecycleHostApi.reset`, sent once before the first `listen`, and
  `NetworkHostApi.setProbeUrl` and `NetworkHostApi.confirm`: answer
  `[null]`;
- `NetworkHostApi.revalidate`: answer an error, read as no verdict.

A platform error is printed to the console in debug builds, never sent
to `FlutterError.onError`, so it does not fail such a test.

To test the reactions of your app to the network, override it like any
other part:

```dart
Daemon.instance.debugOverride(
  const DeviceState(
    network: DeviceNetwork(
      kind: NetworkKind.wifi,
      reachability: NetworkReachability.captive,
      isMetered: false,
    ),
    app: AppInfo.unknown,
    hardware: DeviceHardware.unknown,
  ),
);
```

### FAQ

#### Do I need to call anything in `main`?

No. The plugin registers itself and `Daemon.instance` is created on first
use. Nothing runs until you follow a part.

#### Why is a part null?

`value` is `null` until the part is first read or followed. After that, a
`null` from `value` or `read()` means the platform does not report that
part (see the table, or `isSupported`), or its native code could not
answer. Its stream never emits either.

#### Does following a part drain the battery?

Only while you follow it. The native observers start with the first listener
and stop with the last one. Cancel your subscriptions when a screen or a
service goes away, and the part goes back to sleep.

#### What is the difference between a part and an event?

A part holds a value: `value` gives the last one known, `read()` asks the
device, and a new listener of its stream gets the last one at once. An
event has no value: a new listener only hears what happens after it
subscribed.

#### Should I use `stream` or `watch`?

Use a part's `stream` (or `read()`) in a service: it is typed and simple.
`watch` is for a caller whose set of topics changes over time.

#### How do I hand a part to code that expects an observable?

There is nothing to wrap: a part is already an `Observable<T?>`. Pass it as
it is, or derive what you need with `map`:

```dart
final Observable<DeviceBattery?> battery = Daemon.instance.battery;
final level = Daemon.instance.battery.map((battery) => battery?.level);
```

### Words

The code and this README use these words, each with one meaning:

| Word | Meaning |
| --- | --- |
| device | The machine the app runs on, with its system, as `Daemon` reports it. |
| part | One thing the device reports with a value, like the battery: a `DaemonPart`, which is an `Observable`. |
| read | Ask the device for the value of a part now, with `read()`, without following it. |
| event | One thing the device does without a value, like a shake: a `DaemonEvent`. |
| topic | A part as `Daemon.watch` names it, a `DaemonTopic`. The app and the hardware share the `identity` topic. |
| state | Every followed part at once, a `DeviceState`. |
| follow | Listen to a part, an event or a set of topics; the device only watches what is followed. |
| family | The systems a value must work on, all of them, to be reported: mobile, desktop or web. |
| bridge | The contract between Dart and the native code of one part, in `pigeons/daemon/`. |
| group | A feature of the native code with its own folder on each platform and in `pigeons/`: `daemon` reads the device. |

### How the code is organized

```
lib/src/device/
  daemon.dart        Daemon, where every caller starts
  follow/            what a caller holds: DaemonPart, DaemonEvent, DaemonSubscription
  models/            the values, one folder per family of parts, and the families of systems
  hub/ sources/      what decides which parts the device watches
  network/           what the requests of the app teach: quality, stalls, debounce
  adapters/          the device handed to log, the analytics and the jobs
  native/            phones and desktops, one file per part in parts/
  web/               the browsers
pigeons/daemon/          the contract of each bridge
lib/gen/bridge/daemon/   the Dart side of each bridge, generated
tool/                    generate_bridge.dart regenerates every bridge of every group
android/src/main/kotlin/dev/caleb/daemon/          the Kotlin code (package dev.caleb.daemon)
darwin/fiber_services/Sources/fiber_services/daemon/   the Swift code, iOS and macOS
windows/daemon/ linux/daemon/                      the C++ and the GObject code
```

Adding a native part takes a contract in `pigeons/daemon/`, a run of
`dart run tool/generate_bridge.dart`, a `NativePart` subclass in
`native/parts/`, a field of `DeviceState`, a `DaemonTopic` and a
`DaemonPart` of `Daemon`. Its native code goes in the `daemon` folder of
each platform, started by `DaemonPlugin`, which `FiberServicesPlugin`
starts: [Native code](internals.md#native-code) shows the groups. Generated
files are never edited by hand.

The tests mirror `lib/src/device/` under `test/src/device/`,
`test/scenarios/daemon/` covers whole paths (native messages, events,
lifecycles, the web), and their fakes are in `test/support/daemon/`. The
native unit tests are in `android/src/test/kotlin/dev/caleb/daemon/`,
`windows/daemon/test/` and `linux/daemon/test/`, and in `ios/RunnerTests/` and `macos/RunnerTests/` of the
example, whose `integration_test/` reads the real device on each platform.

### Main classes

| Class | Role |
| --- | --- |
| `Daemon` | The device. `Daemon.instance` holds every part and event, plus `watch`, `state`, `debugOverride` and `debugReset`. |
| `DaemonPart<T>` | One part, an `Observable<T?>`: `value`, `stream`, `read()`, `topic`, `isSupported`. |
| `NetworkPart` | The network part, plus `report()` and `probeUrl`. |
| `DeviceNetwork` | `reachability`, `transports`, `isMetered`, `isConstrained`, `quality`, and `isOnline`. |
| `RequestOutcome`, `RequestTimer` | What one request of the app gave, for `report()`. |
| `DaemonEvent` | One kind of event: `stream`. |
| `DaemonSubscription` | A follower of several topics, from `Daemon.watch`: `topics`, `changedTopics`, `cancel()`. |
| `DaemonTopic` | The topics that can be watched on their own. |
| `DeviceState` | Every followed part at once, for `watch` and `debugOverride`. |

## Jobs

A queue of work that outlives the screen that asked for it. You write each kind of
job as a small immutable class, enqueue it with its typed parameters, and the queue
saves it on the device until it is done: by priority, with retries that wait longer
after each failure, when the network is there, after the jobs it depends on, and again
at the next launch if the app was killed on the way.

```dart
@Job('upload_photo')
final class UploadPhoto extends JobTask {
  final PhotoId photoId;

  const UploadPhoto(this.photoId);

  @override
  List<JobRequirement> get requires => const [JobRequirement.network];

  @override
  Future<JobOutcome> run(JobContext context) async {
    await Services.photos.upload.send(photoId);
    return const JobOutcome.done();
  }
}

await Jobs.enqueue(task: UploadPhoto(photo.id));
```

### Words

The package and this page use a few words in one sense each:

| Word | Meaning |
|---|---|
| task | An instance of a class marked `@Job`, such as `UploadPhoto(42)`: its fields and its `run`. |
| kind | What every task of one class shares: its `@Job` name, how its fields are saved, where it runs (`JobType`). |
| job | One task kept in the queue, with its id, its state, its priority and its attempts. |
| registry | Every kind of an app, generated in `lib/gen/jobs.g.dart` (`JobRegistry`). |
| attempt | One call of `run` for a job, from its start to its end. |
| outcome | What `run` answers: done, retry or fail (`JobOutcome`). |
| setback | An end of an attempt after which the job is tried again while it has attempts left: an answer of retry, an error thrown, a background task that crashed, a timeout. |
| requirement | What the device must offer before an attempt starts: the network, an unmetered network, a charger. |
| dependency | A job another job waits for, given with `after`. |
| key | A `JobKey` that keeps one job of its kind queued or running at a time. |
| periodic job | The job of a kind marked `@Job('name', every: ...)`, which the queue schedules at each start and runs again after each run. |
| row | One job, one attempt or one dependency as the database keeps it (`JobRow`, `AttemptRow`, `DependencyRow`). |
| pick | The read of the next jobs to run: queued, due, their requirements met and their dependencies done. |
| mask | The requirements of a job kept as one integer, one bit per `JobRequirement`. |

### Why

Some work cannot be done at the moment the user asks for it. A photo is taken in the
metro, a form is sent while the server is down, a sync should wait for a Wi-Fi. Done
inside a service, that work is lost the moment the system kills the app, and every
service ends up writing its own retries, its own timers and its own "is the network
back?" listener.

The queue does it once:

- **Kept on the device.** Each job is saved with the parameters of its task. A job that
  was waiting, failing or even running when the app died is picked up at the next launch.
- **Typed.** A task is a plain class. The generator refuses at build time a field it
  could not save, so a task never comes back half read.
- **Polite.** Two jobs run at a time by default, the most urgent first. A failed
  attempt waits before the next one, a bit longer each time, with some randomness so
  that a hundred jobs that failed together do not all retry in the same second.
- **Light.** The network and the battery are watched only while a queued job needs them,
  and a widget test is never left with a pending timer.
- **Smooth.** A task that computes runs in the background with `@Job.background`, so the
  screens keep drawing. See [Where tasks run](#where-tasks-run).

The jobs run while the app is open: a job due while the app is closed runs at the next
launch.

### Where it lives

The queue is part of service_core: its code is in `lib/src/jobs/`, its tables in
`lib/gen/database/jobs.tables.g.dart` and `lib/gen/database/jobs.schema.g.dart`, and its code generator in
`lib/builder.dart`, next to the one of the services. It comes with `fiber_services`, which
also generates the registry and starts the queue in `FiberServices.initialize()`:

```yaml
dependencies:
  fiber_services:
    git:
      url: https://github.com/<organization>/caleb.git
      path: fiber/services
      ref: v1.0.0
```

```dart
import 'package:fiber_services/fiber_services.dart';
```

The jobs are saved in the encrypted database of the app (see [Storage](#storage)), so the
pubspec of the app needs the `hooks` block described in the
[database README](../../../packages/database/README.md#encryption).

### Getting started

#### 1. Write a task

A task is a `final class` that extends `JobTask`, marked `@Job` with the name it is
saved under. Its constructor is `const` and unnamed, and each parameter sets
the field of its name (`this.photoId`):

```dart
@Job('upload_photo')
final class UploadPhoto extends JobTask {
  final PhotoId photoId;
  final String? caption;

  const UploadPhoto(this.photoId, {this.caption});

  @override
  Future<JobOutcome> run(JobContext context) async {
    final response = await Services.photos.upload.send(photoId, caption);
    return switch (response.statusCode) {
      200 => const JobOutcome.done(),
      429 || 503 => JobOutcome.retry(response.retryAfter),
      _ => const JobOutcome.fail('The server refused the photo.'),
    };
  }
}
```

A task holds values, never a service or a callback: it may run at the next launch, long
after the object that enqueued it is gone. It reads what it needs in `run`.

#### 2. Generate the registry

```sh
dart run fiber_services:build
```

This writes `lib/gen/jobs.g.dart`, with `ServicesJobs.registry` for a package named
`services`. `FiberServices.initialize()` picks it up on its own.

#### 3. Enqueue

```dart
final id = await Jobs.enqueue(task: UploadPhoto(photo.id));
```

That is all. The job runs as soon as there is room, and runs again at the next launch if
the app dies first.

#### Without Fiber

Add `build_runner` to the dev dependencies, run `dart run build_runner build`, and start
the queue yourself:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Jobs.initialize(
    registry: MyAppJobs.registry,
    requirements: const JobRequirements.none(),
  );
  runApp(const App());
}
```

`requirements` is where the queue reads the network and the battery of the device; see
[Requirements](#requirements) to give a real one when a job requires them.

The Jobs page of the [example](../example/lib/src/jobs) enqueues the tasks of this section; the
example starts the queue through `FiberServices.initialize()`.

### Annotations at a glance

| Annotation or member | What it does |
| --- | --- |
| `@Job('upload_photo')` | Makes a `JobTask` class a kind of job, saved under that name, run next to the screens. |
| `@Job.background('resize_photo')` | The same, run in the background: for a task that keeps the processor busy. |
| `@Job('sync_tasks', every: Duration(hours: 6))` | A periodic kind, scheduled by the queue at each start. `@Job.background` takes `every:` too. |
| `@Convert(UriConverter())` | On a field: saves a type the queue does not know through a `ColumnConverter` of `database`, such as a converter the project writes. |
| `JobPriority get priority` | Overridden on a task: which ready job starts first. `normal` by default. |
| `List<JobRequirement> get requires` | Overridden on a task: what the device must offer before an attempt starts. None by default. |
| `RetryPolicy? get retry` | Overridden on a task: how many attempts, and the wait between them, in place of `JobsOptions.retry`. |
| `JobKey? get unique` | Overridden on a task: a key that only one queued or running job holds at a time. None by default. |
| `Duration? get timeout` | Overridden on a task: how long one attempt may run, in place of `JobsOptions.timeout`. |

A field may be an `int`, a `double`, a `bool`, a `String`, a `DateTime`, a `Duration`, a
`Uint8List`, an enum, or an extension type over one of them, nullable or not. A
`DateTime` comes back in UTC, as the same moment. Anything else, such as a `List<String>` or a `Map`, needs a `@Convert`.

### Enqueueing

A task says how it runs. Its getters may read its fields, so every place that enqueues
an upload uploads it the same way:

```dart
@Job('upload_photo')
final class UploadPhoto extends JobTask {
  final PhotoId photoId;

  const UploadPhoto(this.photoId);

  @override
  JobPriority get priority => JobPriority.high;

  @override
  List<JobRequirement> get requires => const [JobRequirement.network];

  @override
  JobKey get unique => JobKey('upload:$photoId');

  @override
  RetryPolicy get retry => const RetryPolicy.exponential(attempts: 10);

  @override
  Future<JobOutcome> run(JobContext context) async { ... }
}
```

| Getter | Default | What it does |
| --- | --- | --- |
| `priority` | `normal` | Among the jobs ready at the same time, `high` runs first, then `normal`, then `low`. |
| `retry` | `JobsOptions.retry` | How many attempts, and how long to wait after each failure. |
| `requires` | none | What the device must offer before an attempt starts. |
| `unique` | none | A key that only one queued or running job holds at a time. |
| `timeout` | `JobsOptions.timeout` | How long one attempt may run. |

`Jobs.enqueue` then takes the task, and only what depends on the call:

```dart
final id = await Jobs.enqueue(task: UploadPhoto(photo.id));
await Jobs.enqueue(task: NotifyFriends(photo.id), after: [id]);
await Jobs.enqueue(task: CleanCache(), runAt: DateTime.now().add(const Duration(minutes: 1)));
```

| Parameter | Default | What it does |
| --- | --- | --- |
| `after` | none | The jobs that must be done first. A job listed twice counts once. |
| `runAt` | now | When the job may run first. |

Among the ready jobs, the queue picks the highest priority, then the one due first, then
the one enqueued first, up to `JobsOptions.concurrency` at a time.

#### Outcomes and retries

`run` answers how the attempt went:

- `JobOutcome.done()`: the job is done, and the jobs waiting for it may run.
- `JobOutcome.retry([after])`: the attempt failed for a reason that may pass. The job runs
  again after `after`, the time a server asked for in its `Retry-After`, or after the
  wait of its policy.
- `JobOutcome.fail(reason)`: the job failed for good, for `reason`. It is not tried again.

A task that throws fails its attempt too, and is tried again like `retry()`, with the type
and the message of what it threw kept on the job. Every attempt counts, so a job that
always fails stops once its attempts are used up, and ends `failed`.

The wait doubles after each failed attempt, from `first` up to `max`, and each wait is
shortened by a random part of up to a fifth:

| After attempt | Wait of `RetryPolicy.exponential()` |
| --- | --- |
| 1 | 4 to 5 s |
| 2 | 8 to 10 s |
| 3 | 16 to 20 s |
| 10 | 34 to 43 min |
| 11 and later | 48 to 60 min |

`RetryPolicy.none()` gives a job a single attempt.

#### Requirements

```dart
@override
List<JobRequirement> get requires => const [JobRequirement.unmeteredNetwork];
```

The queue does not read the device itself: it asks the `JobRequirements` it was started
with. `FiberServices.initialize()` gives it the device the app runs on, through
service_core. Each requirement is then offered only where it means the same on every
system of a family:

| Requirement | Met when | Phones | Desktops | Web |
| --- | --- | :-: | :-: | :-: |
| `network` | the internet really answers | yes | yes | yes |
| `unmeteredNetwork` | the internet answers on a network not billed by the amount used | yes | yes | no |
| `charging` | the device is charging, full, or has no battery | yes | yes | no |

On the web, `Jobs.enqueue` refuses `unmeteredNetwork` and `charging` with a
`JobsException` of code `unsupportedRequirement`, rather than keeping a job that would
never run. A requirement listed twice counts once, and the order of the list does not
matter. A requirement is checked before each attempt starts: a running upload is not
stopped when the network drops, it sees the error of its request and asks to retry.

An app without `fiber_services` gives `Jobs.initialize` its own `JobRequirements`: say which
requirements it `supports`, and `watch` whether each one is met. With
`const JobRequirements.none()`, every requirement is refused at `Jobs.enqueue`.

#### Dependencies

```dart
final upload = await Jobs.enqueue(task: UploadPhoto(photo.id));
await Jobs.enqueue(task: NotifyFriends(photo.id), after: [upload]);
```

A job waits until every job of `after` is done, whatever its priority. When one of them
fails for good or is cancelled, every job that waits for it, directly or through other
jobs, is cancelled with `JobErrorKind.dependencyFailed`. A job enqueued after a job that
already failed is kept as cancelled at once, and one after a job already done runs at
once.

`after` refuses an unknown id (`jobNotFound`), and a periodic job (`invalidOptions`),
which is never done.

#### Unique keys

```dart
@override
JobKey get unique => JobKey('upload:$photoId');
```

While a job holding a key is queued or running, enqueueing another job with the same key
gives back the id of the first one, and keeps it as it is: its task, its priority and its
time. The policy is "keep", not "replace", so that a tap repeated on a slow screen never
uploads the same photo twice, and never pushes back a job that was about to run. If the
call gives `after`, the kept job waits for those jobs too while it is still queued; a
dependency that would make it wait for itself is refused with `JobsErrorCode.cycle`.

The key is free again once its job is done, failed or cancelled. `Jobs.byKey(key)` gives
the job holding it, or else the last one enqueued with it.

#### Periodic jobs

```dart
@Job('sync_tasks', every: Duration(hours: 6))
final class SyncTasks extends JobTask {
  const SyncTasks();

  @override
  List<JobRequirement> get requires => const [JobRequirement.network];

  @override
  Future<JobOutcome> run(JobContext context) async { ... }
}
```

Nothing calls it. The generated registry lists it as periodic, and `Jobs.initialize`
(so `FiberServices.initialize()`) schedules it at each start, under its `@Job` name as its
key. It runs at the first start, then again six hours after each run ends. It never
ends: once it is done, or failed for good, it is queued again for its next run with its
attempts counted from zero, and its last error stays readable. Its priority,
requirements and retry policy come from its getters, like any task.

At the next start, the job that holds the name is kept with its next run where it was,
and takes the interval and the getters of now. Remove `every:`, or the class, and the
job is cancelled at the next start. `Jobs.cancel` stops it until the next start, which
schedules it again.

A periodic class has a const constructor without parameters, since the queue builds the
task on its own: it reads what it needs in `run`. It can still be enqueued by hand, say
for a "Sync now" button: `Jobs.enqueue(task: const SyncTasks())` adds a job that runs
once, next to the periodic one.

### Inside a running task

`JobContext` tells the task which job and which attempt it runs, and how to report back:

```dart
@override
Future<JobOutcome> run(JobContext context) async {
  for (var sent = 0; sent < chunks.length; sent++) {
    if (context.isCancelled) {
      return const JobOutcome.retry();
    }
    await send(chunks[sent]);
    context.progress((sent + 1) / chunks.length);
  }
  return const JobOutcome.done();
}
```

`isCancelled` turns true when the job is cancelled, when its timeout passes, or when the
queue stops. A long task checks it between its steps; `context.cancelled` is a future
for one that waits on something it can drop.
`progress` takes a value from 0 to 1, shown in `JobInfo.progress` while the attempt runs.

### Where tasks run

A task runs next to the screens. While it waits on the network or on a file, that costs
nothing. But a task that computes, such as one that resizes an image, hashes a file,
parses a large document or compresses data, freezes the screens until it returns: 200 ms
of work is a dozen frames the user never sees.

Mark such a task `@Job.background` and it runs in the background:

```dart
@Job.background('resize_photo')
final class ResizePhoto extends JobTask {
  final String path;
  final int width;

  const ResizePhoto(this.path, this.width);

  @override
  Future<JobOutcome> run(JobContext context) async {
    final resized = resize(File(path).readAsBytesSync(), width);
    File('$path.small').writeAsBytesSync(resized);
    return const JobOutcome.done();
  }
}
```

Nothing else changes: it is enqueued, retried, cancelled and read like any other job.

| | `@Job` | `@Job.background` |
| --- | --- | --- |
| Right for | a task that mostly waits: requests, files, the database | a task that computes: images, hashing, parsing, compression |
| Its fields, `JobContext` (`progress`, `isCancelled`, `cancelled`) | yes | yes |
| `dart:io`, `http`, pure Dart packages, plugins | yes | yes |
| `Services`, `Jobs`, `Log`, `Analytika`, other singletons of the app | yes | no, and the generator refuses the first four |
| Widgets, `BuildContext` | no, a task has no screen | no, and the generator refuses them |
| A timeout | cancels the context; the task runs on until it returns | stops the task: the job can run again at once |
| On the web | next to the screens | next to the screens too |

- `JobsOptions.workers` sets how many background tasks run at the same time, one or two
  by default depending on the device.
- A background task that crashes, out of memory for example, fails its attempt with
  `JobErrorKind.crashed` and is tried again like after an error.
- `JobsOptions.workerSetup` is a top-level or static function run once in the background
  before the first background task: the place to set up what those tasks share, such as
  an HTTP client.

The generator reads the code of the class of a background task, not the functions it
calls: a singleton reached deeper down is not refused, and fails at run time with its
own error (`Jobs` throws `notInitialized`). On the web, keep the work of a background
task small, or split it into steps with `await`.

The queue itself stays light next to the screens: it lets the screen draw after every
4 ms of work, its own and that of the short tasks it runs. Ten thousand ready jobs that
return at once drop no frame, nor do hundreds of jobs that each compute for a
millisecond.

### Reading the jobs

Every read is a `JobsObservable<T>`, an `Observable<T>` of [observable](../../../packages/core/observable/README.md):
`value` gives the result now, and `stream` gives it, then again each time it changes:

```dart
Jobs.pending.count.stream.listen(showBadge);
Jobs.byId(id).stream.listen(showUpload);
final failed = Jobs.failed.value;
```

A read can be kept and listened to by several widgets at once. A screen builds its first
state from `value` and follows `stream`.

When the queue is not started, `value` throws a `JobsException` of code
`notInitialized`, and a `stream` adds that exception and ends. `Jobs.dispose()` ends the
streams listened to.

`Jobs.isInitialized` is an `Observable<bool>` too: `Jobs.isInitialized.value` says
whether the queue runs now, and its `stream` follows it, `true` once `initialize()`
completes and `false` again from `dispose()`.

| Read | Gives |
| --- | --- |
| `Jobs.pending`, `running`, `done`, `failed`, `cancelled`, `ofState(state)` | the jobs in that state, each with its `count` |
| `Jobs.byId(id)` | one job, `null` when there is none |
| `Jobs.byKey(key)` | the job holding the key, else the last one with it |
| `Jobs.attempts(id)` | every attempt of a job: when it ran, how it ended, its error |

A `JobInfo` holds the state, the priority, the attempts, the next run, the requirements
(each once, in the order of `JobRequirement.values`), the key, the interval, the last
error and the progress of a job, never the parameters of its task. `JobInfo`, `JobAttempt`
and `JobError` compare by their fields (they use `Parity`), so a job read twice without a
change is equal to itself.

### Cancel and retry

```dart
await Jobs.cancel(id);
await Jobs.retry(id);
```

`cancel` stops a queued job at once, with the jobs that wait for it. A running job sees
`isCancelled` turn true and ends `cancelled` once its attempt returns, whatever it
answers. A finished job stays as it is, and `cancel` answers `false`.

`retry` queues a failed or cancelled job again, as if it were new: no attempt, no error,
due now. It refuses a job that waits for a job that failed (retry that one first), and a
job whose key another job holds now. The jobs cancelled because of it stay cancelled.

`Jobs.pause()` and `Jobs.resume()` stop and restart the start of new attempts; jobs can
still be enqueued while the queue is paused.

### Options

```dart
await FiberServices.initialize(
  jobs: const JobsOptions(
    concurrency: 2,
    retry: RetryPolicy.exponential(),
    timeout: Duration(minutes: 10),
    keepFinishedFor: Duration(days: 7),
  ),
);
```

| Option | Default | What it does |
| --- | --- | --- |
| `concurrency` | 2 | How many jobs run at the same time. |
| `retry` | `RetryPolicy.exponential()` | The policy of a job enqueued without one. |
| `timeout` | 10 minutes | How long one attempt may run, `null` for no limit. |
| `keepFinishedFor` | 7 days | How long finished jobs and all attempts stay readable. |
| `workers` | `JobWorkers.auto()` | How many background tasks run at the same time: `JobWorkers(3)`, or `JobWorkers.none()` to run them next to the screens. |
| `workerSetup` | none | A top-level function run once in the background before the first background task. |

An attempt that runs past its timeout counts as failed with `JobErrorKind.timedOut`, and
its context is cancelled. A task that never looks at its context keeps running anyway:
its result is ignored, and its job does not start again before it returns.

### When the app stops

- **Killed during an attempt.** At the next launch, that attempt counts as
  `interrupted` and the job runs again after the wait of its policy, or fails if that was
  its last attempt. The attempt counts so that a job that crashes the app cannot crash
  it at every launch.
- **Disposed.** `Jobs.dispose()`, which `FiberServices.dispose()` calls, cancels the
  context of each running task and puts its job back in the queue without counting the
  attempt: a clean stop is not the fault of the job.
- **Old jobs.** The finished jobs and the attempts older than `keepFinishedFor` are
  forgotten when the queue starts.

### Logs

The queue logs to [log](../../../packages/core/log/README.md) under the tag `jobs` (`Jobs.logTag`): each
job enqueued, each attempt started, done or failed with its next wait, each job failed
for good or cancelled. An entry names the job by its kind and its id, never by its
parameters.

### Errors

Every call throws one type, `JobsException`, with a `code` of `JobsErrorCode`:

| Code | When |
| --- | --- |
| `notInitialized` | a call before the queue started, or after it stopped |
| `invalidOptions` | options, a retry policy or an interval out of bounds, or a dependency on a periodic job |
| `unknownJob` | a task without `@Job` in the registry, or two jobs of one name |
| `jobNotFound` | an id that names no job |
| `cycle` | a dependency that would make a job wait for itself |
| `keyInUse` | a retry whose key another job holds |
| `notRetryable` | a retry of a job that is not failed or cancelled, or that waits for one |
| `unsupportedRequirement` | a requirement this system does not report |
| `unavailable` | the saved jobs could not be opened, read or written, with the cause |

A periodic task is checked when the queue starts: a retry policy it cannot follow or a
requirement this system does not report makes `Jobs.initialize` throw, as `Jobs.enqueue`
would for a task enqueued by hand.

A saved job whose `@Job` was removed or renamed fails with `JobErrorKind.unknownJob`, and
one whose fields can no longer be read back, after a field changed its type, with
`JobErrorKind.undecodable`. Keep the name of a job and the types of its fields once a
version of the app has shipped it.

### What the generator refuses

Each refusal names the class and what to change:

- a class that does not extend `JobTask`, is not `final`, is abstract, private or generic;
- a name that is not lowercase letters, digits and underscores starting with a letter,
  or longer than 64 characters;
- a class without a `const` unnamed constructor, or a parameter that is not `this.field`;
- an `every:` on a class whose constructor takes parameters, since the queue builds a
  periodic task on its own, or an `every:` that is not a positive `Duration`;
- a field of a type it cannot keep, or an extension type over a nullable value;
- a `@Convert` whose converter converts another type, stores a `bool`, an enum or a
  date, or has no `const` constructor without argument;
- two jobs of one name, and two types of one name that the registry would import from
  two libraries;
- a `@Job.background` class whose code names a widget or another class of the widgets,
  material, cupertino, rendering or scheduler layers of Flutter, or `Services`, `Jobs`,
  `Log` or `Analytika`: a background task has none of them.

### Storage

The jobs live in three tables of the encrypted database of the app, so that a job enqueued
before the app was killed still runs after. The tables must keep their names, their
columns and the way they store each value across every version of the app, or a phone that
updates loses the jobs it had queued.

The module is named `jobs` in `build.yaml`, so the tables keep the names they always had:

| Table | Model | What a row is |
|---|---|---|
| `jobs_jobs` | `JobRow` | A job: its `@Job` name, the JSON of its task, its state, priority, attempts, retry columns, next run, interval, requirements, keys, last error and times. |
| `jobs_attempts` | `AttemptRow` | One attempt of a job: its number, start, end, result and error. Deleted with its job. |
| `jobs_dependencies` | `DependencyRow` | That one job waits for another. Deleted with either job. |

The values are stored as they always were: a state, a result and an error kind by name, a
priority by its place in `JobPriority` (`high` is 0), the requirements as a mask (`network`
is 1, `unmeteredNetwork` 2, `charging` 4), times and durations in microseconds. `jobs_jobs`
is indexed on `(state, priority, next_run_at)` for the pick and on `(state, next_run_at)`
for the next wake-up, so neither sorts the queue.

`JobsDao` is the only class that touches the tables. It is internal: an app reads the jobs
through `Jobs`, never through the DAO. Every method is synchronous, as the database is, and
decides nothing: the queue says what to write, and the DAO how.

| Method | What it does |
|---|---|
| `JobsDao.open({database, keys})` | Opens the tables in the database of the app, and the database first when no other package did. |
| `transaction(action)` | Runs reads and writes together, all kept or none. |
| `insert({draft, after})` | Inserts a job and the jobs it waits for, and answers its id. A key held by a queued or running job refuses it. |
| `addDependencies({job, after})` | Makes a job wait for more jobs. |
| `find(id)` | One job, or `null`. |
| `activeWithKey(key)`, `latestWithKey(key)` | The job queued or running under a key; the last job given it. |
| `inState(state)`, `countInState(state)` | The jobs of one state, in the order of that state, and how many. |
| `attemptsOf(id)` | The attempts of a job, the first first. |
| `ready({now, unmetMask, limit})` | The pick: the most urgent first, then the one due first, then the one inserted first, stopped at `limit`. |
| `nextDue(now)` | The first time after `now` a queued job is due. |
| `anyQueuedRequiring(requirement)` | Whether a queued job needs a requirement. |
| `reaches({target, from})`, `stoppedDependencies(id)` | Whether a dependency would close a loop; the dependencies that failed or were cancelled. |
| `startAttempt`, `endAttempt`, `interruptAttempts`, `putBack` | The attempts: started, ended, interrupted by a killed launch, undone. |
| `requeue`, `finish`, `retry`, `cancelWaiting` | The moves of a job: queued again, ended, queued again as new, and the cancel of every queued job of a chain. |
| `setProgress`, `setPeriodic` | The progress of an attempt; the options of a periodic job. |
| `activePeriodic()`, `running()` | The periodic jobs that hold their key; the jobs a killed launch left running. |
| `purge(before)` | Deletes the jobs ended before a time, and the attempts started before it. |
| `close()` | Releases the lease of the database. |

A write the tables refuse throws a `DatabaseWriteRejectedError`, a call after `close()` a
`DatabaseLeaseReleasedError`, and `open` the `DatabaseSetupError`s of the database as they
are.

After a change of a model, run `dart run build_runner build` in this folder and commit
`lib/gen/database/jobs.tables.g.dart` and `lib/gen/database/jobs.schema.g.dart`. The second file is the
history of the published versions: never delete it, or a phone that holds a later version
refuses the tables. `fiber doctor` checks that it is there. The tests of
`test/scenarios/jobs/stored_format_test.dart` check that the tables keep the names, the columns
and the stored format of the first version: a job written by an earlier version of the app
reads back and is picked.

### Testing

`package:fiber_services/testing.dart` starts a queue that keeps nothing between tests, with a clock
you move by hand and requirements you meet by hand.

```dart
final clock = JobsTestClock();
final requirements = FakeJobRequirements(met: []);

setUp(() => startJobsForTest(
  registry: TestJobs.registry,
  clock: clock,
  requirements: requirements,
));
tearDown(Jobs.dispose);

test('an upload waits for the network, then retries after its wait', () async {
  final id = await Jobs.enqueue(task: UploadPhoto(const PhotoId(1)));
  requirements.set(requirement: JobRequirement.network, met: true);
  await Jobs.idle;

  clock.advance(const Duration(seconds: 5));
  await Jobs.idle;

  expect(Jobs.byId(id).value?.state, JobState.done);
});
```

`Jobs.idle` completes once no attempt runs and nothing more is ready. A periodic kind of
the registry is scheduled by `startJobsForTest` too, as by `Jobs.initialize`.

A background task runs in real time, outside the fake time of a widget test. In a `test`,
`await Jobs.idle` waits for it as for any task. In a `testWidgets`, let real time pass
with `tester.runAsync` and pump until the screen shows the result, as the example does,
or use `JobsOptions(workers: JobWorkers.none())` to run background tasks next to the
screens. Without a `JobsTestClock`, `fakeAsync` and the fake time of a widget test move
the clock of the queue too. With the services of
`fiber_services`, `FiberServicesTestBed.start` starts the queue as the app does, on the
device that service_core reads: set the network with `Daemon.instance.debugOverride` when
a job requires it.

### FAQ

#### Do the jobs run while the app is closed?

No. They run while the app is open, and a job due while it is closed runs at the next
launch.

#### Why does a task read its services in `run` rather than in its constructor?

Because the constructor runs when the job is enqueued and again at the next launch,
from the stored parameters. Only values survive that trip.

#### Can I change a task once it shipped?

Rename the class freely: only the name of `@Job` is saved. Adding a nullable field is
fine. Removing a field, changing its type or renaming the job leaves the saved jobs
unreadable, and they fail with `undecodable` or `unknownJob`.

#### Does the queue keep personal data?

Only what your tasks hold. Keep ids in the fields of a task and in its key, never an
email or a name, and keep the message of your exceptions free of them: the error of the
last attempt is saved with the job.

### Main classes

| Class | Role |
| --- | --- |
| `Jobs` | Starts and stops the queue, enqueues, cancels, retries, reads |
| `JobTask`, `@Job`, `@Job.background` | A kind of job, the name it is saved under, where it runs, how often, and how its jobs run |
| `JobRunner`, `JobWorkers` | Next to the screens or in the background, and how many background tasks run at once |
| `JobOutcome` | `done()`, `retry([after])` or `fail(reason)` |
| `JobContext` | The id, the attempt, `isCancelled` and `progress` of a running attempt |
| `RetryPolicy` | The attempts and the waits between them |
| `JobsOptions` | Concurrency, default policy, timeout, how long finished jobs are kept, workers |
| `JobInfo`, `JobAttempt`, `JobError` | What the reads give |
| `JobsObservable`, `JobGroup` | One read, an observable with `value` and `stream` |
| `JobsException`, `JobsErrorCode` | The only error of the queue |
| `JobRegistry` | The kinds of jobs, generated |

### How the code is organized

`lib/fiber_services.dart` exports what an app uses of the jobs, `lib/testing.dart` what its
tests use, and `lib/builder.dart` the code generator. Everything else is under
`lib/src/jobs/`, one public concept per file:

```
lib/src/jobs/
  jobs.dart       Jobs, the one entry of the queue
  annotations/    @Job, @Job.background and JobRunner
  task/           JobTask, JobContext and JobOutcome: what a task writes
  models/         what the reads give: JobInfo and JobAttempt, and the values the rows
                  keep: JobId, JobKey, JobName, JobPriority, JobRequirement, JobState,
                  JobAttemptResult, JobError and JobErrorKind
  options/        JobsOptions, RetryPolicy and JobWorkers
  errors/         JobsException and JobsErrorCode
  registry/       JobRegistry, JobType and JobParams
  read/           JobsObservable and JobGroup
  engine/         the scheduler: admission, picking, attempts, state changes
  host/           where attempts run: next to the screens or in the background
  worker/         the background isolates: the pool, the worker and their messages
  store/          JobStore: the writes of the JobsDao, told to the reads
    table/        JobRow, AttemptRow, DependencyRow and the SQL of the pick
    columns/      AttemptId and RequirementsConverter
  requirement/    JobRequirements, where the queue reads the device
  clock/  log/
```

The code generator is in `lib/src/tooling/jobs/`, never in the app, and
`startJobsForTest`, `JobsTestClock` and `FakeJobRequirements` in `lib/src/testing/jobs/`.

`lib/gen/database/jobs.tables.g.dart` is the generated code of the tables, never edited, and
`lib/gen/database/jobs.schema.g.dart` their history, committed. Only `store/` holds SQL: the
engine reads and writes the rows through `JobStore`, which calls `JobsDao` and tells the
reads.

The tests follow the same layout under `test/src/jobs/`, `test/scenarios/jobs/` runs the
whole queue, or the whole generator, on real tasks, and `test/support/jobs/` holds the
tasks and the helpers they share.

### Related packages

- [database](../../../packages/database/README.md): the encrypted database those tables live in.
- [log](../../../packages/core/log/README.md): where each attempt is logged.

`FiberServices.initialize()` starts the queue paused until the services are created, with
the requirements read from the device (see [The start order, step by step](#the-start-order-step-by-step)).

## Preferences

The preferences keep the small values your app remembers between two launches: a theme, a flag, a counter, the last screen opened. You declare each one once, with its key, its type and its default value, and read it anywhere without `await`.

```dart
abstract final class AppPreferences {
  static final PreferenceBoolean onboardingDone =
      PreferenceBoolean(key: 'onboarding_done');
}

AppPreferences.onboardingDone.value; // false
await AppPreferences.onboardingDone.set(true);
```

The values live in a table of the encrypted database of [database](../../../packages/database/README.md), and each preference is an `Observable` of [observable](../../../packages/core/observable/README.md), so a screen follows it like any other value of the app.

### Words

This section uses a few words in one sense each:

| Word | Meaning |
|---|---|
| preference | One value the app keeps between two launches, declared once with its key, its type and its default value (`Preference<T>`). |
| key | The name a preference keeps its value under, such as `theme` (`PreferenceKey`). It never changes once the app is published. |
| value | What a preference holds now: the one kept under its key, or its default value while nothing is kept. |
| default value | What a preference reads while nothing is kept under its key, or when what is kept cannot be read. |
| `OrNull` preference | A preference that reads `null` while nothing is kept, such as `PreferenceStringOrNull`. They all are a `PreferenceNullable<T>`. |
| codec | How a value becomes JSON and comes back (`PreferenceCodec<T>`). |
| storage | Where the values are kept between two launches, one JSON text per key (`PreferencesStorage`). |
| row | One value as the database keeps it: its key and its JSON text. |
| store | Every preference at once: keys, reset, clear (`PreferencesStore`). |
| encrypted preference | A preference whose value is encrypted with a key of its own, on top of the encryption of the database. |
| issue | What kept an encrypted value from being read at load (`PreferenceEncryptionIssue`). It never throws. |
| setup error | A mistake of declaration or of use that the developer has to fix (`PreferenceSetupError`). |

### Why

The usual way to keep a preference is a key written by hand at each read and each write, a cast of what the storage gives back, an `await` before the first frame, and a stream you keep in step with the value yourself. A typo in the key, or a `bool` read as a `String`, only shows up on a user's phone.

Here each value gets a declaration instead:

- the key is written once, next to its type and its default value;
- every value is loaded in memory once, at launch, so a read is a plain getter;
- a write is kept in the database first, then emitted to the streams that follow it;
- the writes run one after the other, so two `update((count) => count + 1)` started together count two;
- a mistake of declaration, such as an empty key or a default value out of its bounds, throws an error that says what to write.

### Where it lives

The preferences are part of service_core: their code is in `lib/src/preferences/`,
their table in `lib/gen/database/preferences.tables.g.dart` and its history in
`lib/gen/database/preferences.schema.g.dart`. They come with `fiber_services`, and a service
finds every class of this section in the one library it imports:

```dart
import 'package:fiber_services/fiber_services.dart';
```

`FiberServices.initialize()` loads the preferences before the `init()` of your services,
and `FiberServices.dispose()` releases them after.

A package that only keeps preferences still depends on `fiber_services`, imports
`package:fiber_services/fiber_services.dart`, and adds the `hooks` block that turns on
the encrypted database:

```yaml
hooks:
  user_defines:
    sqlite3:
      source: sqlite3mc
```

### Getting started

Declare your preferences as `static final` fields of one class:

```dart
abstract final class AppPreferences {
  static final PreferenceBoolean legalConditionsAccepted = PreferenceBoolean(
    key: 'legal_conditions_accepted',
  );

  static final PreferenceStringOrNull originalUrl =
      PreferenceStringOrNull(key: 'original_url');

  static final PreferenceEnumeration<ThemeMode> theme = PreferenceEnumeration(
    key: 'theme',
    defaultValue: ThemeMode.system,
    values: ThemeMode.values,
  );

  static final PreferenceInt launchCount = PreferenceInt(key: 'launch_count', min: 0);
}
```

Load them once, before the first read. With fiber_services, `FiberServices.initialize()` does it for you. Without it:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Preferences.initialize();
  runApp(const App());
}
```

Then read and write them anywhere:

```dart
final theme = AppPreferences.theme.value;
await AppPreferences.theme.set(ThemeMode.dark);
await AppPreferences.launchCount.update((count) => count + 1);
await AppPreferences.originalUrl.set(null);
```

Every preference has the same few members, whatever its type: `value`, `stream`, `key`, `defaultValue`, `isEncrypted`, `isStored`, `set(value)`, `update((value) => ...)` and `reset()`. There are no helpers per type: when the new value depends on the one before, write it in `update`. It runs after the writes asked for before it, so it always sees their result.

### Following a preference

Every preference is an `Observable`: it has a `value` and a `stream` that starts with the current value and then gives each new one. A widget follows it with a `StreamBuilder`, and two preferences combine like any other observables:

```dart
StreamBuilder(
  initialData: AppPreferences.theme.value,
  stream: AppPreferences.theme.stream,
  builder: (context, theme) => MaterialApp(themeMode: theme.data, ...),
);

final mustAcceptTerms = Combined.of2(
  a: AppPreferences.legalConditionsAccepted,
  b: AppPreferences.launchCount,
  combine: (a, b) => !a && b > 0,
);
```

A value equal to the one before is not emitted again.

### The types

Each type comes in two classes. The first one always has a value, its default value while nothing is kept. The `OrNull` one reads `null` while nothing is kept, for a value the user has not given yet.

| Value | Class | `OrNull` class | Declaration parameters |
|---|---|---|---|
| `bool` | `PreferenceBoolean` | `PreferenceBooleanOrNull` | |
| `int` | `PreferenceInt` | `PreferenceIntOrNull` | `min`, `max` (non-null only) |
| `double` | `PreferenceDouble` | `PreferenceDoubleOrNull` | `min`, `max` (non-null only) |
| `String` | `PreferenceString` | `PreferenceStringOrNull` | |
| `List<String>` | `PreferenceStringList` | `PreferenceStringListOrNull` | |
| an enum | `PreferenceEnumeration<T>` | `PreferenceEnumerationOrNull<T>` | `values` |
| `DateTime`, kept in UTC | `PreferenceDateTime` | `PreferenceDateTimeOrNull` | |
| `Duration` | `PreferenceDuration` | `PreferenceDurationOrNull` | |
| your own class | `PreferenceObject<T>` | `PreferenceObjectOrNull<T>` | `toJson`, `fromJson` |

Every class takes `key` and `encrypted` (`false` unless you say so), and the non-null ones take a `defaultValue`. All of them are named parameters:

```dart
abstract final class AppPreferences {
  static final PreferenceBoolean onboardingDone =
      PreferenceBoolean(key: 'onboarding_done');

  static final PreferenceString refreshToken =
      PreferenceString(key: 'refresh_token', encrypted: true);

  static final PreferenceStringOrNull lastUrl =
      PreferenceStringOrNull(key: 'last_url');

  static final PreferenceIntOrNull pin =
      PreferenceIntOrNull(key: 'pin', encrypted: true);

  static final PreferenceEnumerationOrNull<ThemeMode> forcedTheme =
      PreferenceEnumerationOrNull(key: 'forced_theme', values: ThemeMode.values);
}
```

`min` and `max` keep a number in its bounds: a value set or read out of them becomes the nearest bound, so `update((count) => count + 1)` stops at the `max`. The `OrNull` numbers take no bounds: a missing number has no place in a range, so check the value before you set it. `values` lists the values an enum preference takes; the ones left out read the default value, or `null`, and setting one of them sets the default value, or `null`.

The `OrNull` classes share the type `PreferenceNullable<T>`, which you use to name any of them at once, such as in a helper that takes a list of them. Each of them also tells `hasValue` and `isNull`. You never build a `PreferenceNullable` yourself: declare the `OrNull` class of your type.

#### From the helpers of 1.0.0

The helpers each type used to have are now one `update` or one `set`:

| Before | Now |
|---|---|
| `flag.toggle()` | `flag.update((value) => !value)` |
| `flag.setTrue()`, `flag.setFalse()` | `flag.set(true)`, `flag.set(false)` |
| `flag.isTrue`, `flag.isFalse` | `flag.value`, `!flag.value` |
| `count.increment()`, `count.decrement(2)` | `count.update((value) => value + 1)`, `count.update((value) => value - 2)` |
| `count.isAtMax`, `count.min` | `count.value == 10`, the bound you declared |
| `name.clear()`, `name.isEmpty` | `name.set('')`, `name.value.isEmpty` |
| `ids.add(id)`, `ids.remove(id)` | `ids.update((value) => [...value, id])`, `ids.update((value) => [...value]..remove(id))` |
| `ids.contains(id)`, `ids.length` | `ids.value.contains(id)`, `ids.value.length` |
| `theme.next()` | `theme.update((value) => ThemeMode.values[(value.index + 1) % ThemeMode.values.length])` |
| `url.clear()` on a nullable | `url.set(null)` |
| `url.valueOr('/home')` | `url.value ?? '/home'` |
| `PreferenceString.nullable('url')` | `PreferenceStringOrNull(key: 'url')` |
| `PreferenceString.encrypted(key: 'token')` | `PreferenceString(key: 'token', encrypted: true)` |
| `PreferenceString.nullableEncrypted('name')` | `PreferenceStringOrNull(key: 'name', encrypted: true)` |

The values your users already have stay where they are: the keys, the JSON and the encryption are the same, so a value written by 1.0.0 reads back as it was.

Every write returns a `Future<bool>`, `false` when the storage refused the value.

Your own class is kept through its JSON:

```dart
static final PreferenceObject<Filters> filters = PreferenceObject(
  key: 'filters',
  defaultValue: Filters.none,
  toJson: (filters) => filters.toJson(),
  fromJson: Filters.fromJson,
);
```

### Encrypted values

Some values deserve more than the encryption of the database: a token, a PIN, the name of the user. Declare them with `encrypted: true`, on any type:

```dart
abstract final class AppPreferences {
  static final PreferenceStringOrNull name =
      PreferenceStringOrNull(key: 'name', encrypted: true);

  static final PreferenceString refreshToken =
      PreferenceString(key: 'refresh_token', encrypted: true);

  static final PreferenceInt failedUnlocks =
      PreferenceInt(key: 'failed_unlocks', min: 0, encrypted: true);

  static final PreferenceObject<Session> session = PreferenceObject(
    key: 'session',
    defaultValue: Session.none,
    toJson: (session) => session.toJson(),
    fromJson: Session.fromJson,
    encrypted: true,
  );
}
```

Everything else stays the same: the value is read without `await`, its `stream` emits each change, and `set`, `update` and `reset` work as for any preference. `isEncrypted` tells which preferences are.

#### What it protects against

On a phone or a desktop, the whole database file is already encrypted: a copy of the file means nothing without its key. An encrypted preference adds a second layer. Its value is encrypted again, with a key of its own, before it reaches the database, so it stays unreadable even to whoever can open the database:

- the database inspector of the DevTools, and any tool that opens the database while the app runs;
- an export of the database, such as the JSON of the module `preferences`;
- a log or a crash report that prints rows of the table.

It also keeps your secrets apart from the rest of the data: a bug or a debug screen that dumps the table shows the encrypted text of the token, never the token.

The key is made on the first write of an encrypted preference and kept in the key store of the system (the Keychain, the Android Keystore, DPAPI or libsecret), apart from the key of the database. A value changed in the database, or moved to another key, is refused rather than read. The value is padded before it is encrypted, so the length of the encrypted text does not tell a `true` from a `false`, or a PIN of four digits from one of eight.

The padding grows by powers of two, from 16 bytes up to 4 KiB, then by steps of 1 KiB. Small values, where a length says the most (a flag, a PIN, a short token), all land in a few sizes, so only a rough order of magnitude shows. Doubling keeps the waste of a small value under its own size, and the steps of 1 KiB above 4 KiB keep a large object from doubling: a value of 5 KiB grows by less than 1 KiB, not by 3.

#### Changing a declaration

Changing `PreferenceStringOrNull(key: 'name')` into `PreferenceStringOrNull(key: 'name', encrypted: true)` in a new version keeps the value of every user: the plain value is read as before, and saved again encrypted after the update. Changing it back saves it plain again the same way.

Two preferences on the same key, one encrypted and the other not, throw a `PreferenceEncryptionConflictError`.

#### When a value cannot be decrypted

None of these cases throws, and none of them deletes anything. The way the database handles a file it cannot open, moving it aside and starting a fresh one, is followed here value by value: a value that cannot be decrypted is kept aside, exactly as it was stored, and its preference reads its default value. The value leaves only when that preference is written again, which replaces it, or reset, or when `Preferences.store.clear()` runs. So the values go one at a time, as the app writes them, never all at once.

A key store can fail for a moment, such as the Android Keystore right after a boot. Before it reports anything, the store is read three times, half a second in all; a key given at the second or third read opens every value as usual.

What could not be read is told by `Preferences.store.issues`, a list of `PreferenceEncryptionIssue` that `FiberServices.initialize()` writes to the logs of `Log` as a warning. An issue names the keys, never the values. Read it once the preferences are loaded, to ask the user to sign in again when the token is gone, for instance:

```dart
final lost = Preferences.store.issues.whereType<PreferenceValueKeyLost>();
if (lost.any((issue) => issue.keys.contains(AppPreferences.refreshToken.key))) {
  showSignIn();
}
```

| Issue | When | What happens to the values |
| --- | --- | --- |
| `PreferenceValueKeyLost` | The key store had no key at all three reads: the app was restored on another device, or the key store was erased. | They are kept aside, and no new key is made while the preferences load. If the key comes back, they read again at the next launch. The first write of an encrypted preference makes a new key; from then on each old value is reported as `PreferenceValueRejected` until it is written or reset. |
| `PreferenceValueKeyUnavailable` | The key store threw at all three reads, such as a Linux desktop without a keyring running. | They are kept, and come back at a launch that gets the key. Until then, a write of an encrypted preference returns `false`. |
| `PreferenceValueRejected` | A value failed its authentication: it was changed in the database, moved from another key, or written with a key lost since. | It is kept aside until it is written or reset. |

#### On the web

On the web, the database is not encrypted either: a key would have to sit in the browser, next to the data it protects, so it would protect nothing (see [database](../../../packages/database/README.md#web)). The encrypted preferences follow the same rule: the declarations are the same, `isEncrypted` stays `true`, but the values are kept as plain JSON, and the key store is never read. Do not keep on the web a secret that the browser of the user must not hold.

### Every preference at once

`Preferences.store` is the `PreferencesStore` of every preference: the keys kept, the reset of one preference, or the reset of all of them when the user signs out. A service of fiber_services reads the same store as `preferences`:

```dart
Future<void> signOut() async {
  await Preferences.store.reset(AppPreferences.originalUrl);
  await Preferences.store.clear();
}
```

### Where the values are kept

Each value is kept as JSON text in the `preferences_values` table of the encrypted database the whole app shares, so the preferences, the logs and the analytics live in one file with one key. `Preferences.initialize()` opens that database when no other package did yet.

A stored value that cannot be read any more (after a change of type, for example) gives back the default value instead of failing.

#### The table

The table has two text columns: `key`, the primary key, and `value`, the JSON text. Its name and its columns must stay the same across every version of the app, or a phone that updates loses its values. The module of the table is named `preferences` in the option `modules` of `build.yaml`, with the folder `lib/src/preferences/`, which is why the table is `preferences_values`, and the history of its versions is kept in `lib/gen/database/preferences.schema.g.dart`. The jobs are the other module of the package, with their own history.

Only one class reads and writes the table, and the rest of the preferences never writes SQL: the preferences load and save through a `PreferencesStorage`, one JSON text per key. `Preferences.initialize()` opens the one on the database, or takes the one a test gives.

After a change of the model of the table, run `dart run build_runner build` in this folder and commit `lib/gen/database/preferences.tables.g.dart` and `lib/gen/database/preferences.schema.g.dart`. Never delete the second file: it is the history of the published versions, and without it a phone that holds a later version refuses the table.

### Errors

The mistakes of declaration are caught for you, each with a `PreferenceSetupError` that says what to write:

- an empty key throws a `PreferenceInvalidKeyError`;
- one key used by two preferences of different types throws a `PreferenceKeyConflictError`;
- a `min` greater than its `max`, a bound that is not a number, or a default value out of the bounds throws a `PreferenceInvalidBoundsError` when the preference is declared;
- a `PreferenceEnumeration` without values, or whose default value is not among them, throws a `PreferenceInvalidValuesError`;
- a value whose codec does not give JSON, such as a `toJson` that returns `null` or a `DateTime`, makes `set` throw a `PreferenceNotEncodableError`. Its message shows the value of a plain preference, to help you find the mistake, but only the key and the type of the value of an encrypted one, so the error never carries a secret into a log or a crash report;
- one key used by an encrypted preference and by a plain one throws a `PreferenceEncryptionConflictError`;
- on the web, an `int` beyond `±9007199254740991` (2^53 - 1) makes `set` and `update` throw a `PreferenceIntPrecisionError`, since a browser would keep it rounded. Like `PreferenceNotEncodableError`, it never shows the value of an encrypted preference;
- reading the `value` of a preference before it is loaded throws a `PreferencesNotInitializedError`, and its `stream`, listened then, sends that error and ends. `Preferences.isInitialized`, an `Observable<bool>`, tells whether the preferences are loaded.

`Preferences.initialize()` throws the `DatabaseSetupError`s of database as they are, such as a `DatabaseNotEncryptedError` when the `hooks` block is missing.

### Testing

A test keeps its preferences in memory with a `MemoryPreferencesStorage`, and releases them at the end:

```dart
setUp(() => Preferences.initialize(storage: MemoryPreferencesStorage()));
tearDown(Preferences.dispose);

test('the onboarding is done once set', () async {
  await AppPreferences.onboardingDone.set(true);

  expect(AppPreferences.onboardingDone.value, isTrue);
});
```

A `MemoryPreferencesStorage` can start with values, given as the JSON text each key holds, to test what an older version of the app left behind. It keeps its values across `close()`, so a test that gives the same storage to a second `Preferences.initialize()` checks what survives a restart:

```dart
final storage = MemoryPreferencesStorage({'launch_count': '2'});
await Preferences.initialize(storage: storage);
await AppPreferences.launchCount.update((count) => count + 1);
await Preferences.dispose();
storage.values; // {launch_count: 3}
```

The tests of `test/scenarios/preferences/` also check that the generated table has the columns of the table written by hand before the typed tables, and that a database written by that older module reads back its values. With fiber_services, `FiberServicesTestBed.start(preferences: MemoryPreferencesStorage())` does the same for the whole service layer.

A test of an encrypted preference also gives a `MemoryKeyStore`, so that the key is kept in memory rather than in the key store of the system. `FiberServicesTestBed` already gives one. To test a lost key or a key store that refuses, change the entry `named(KeyName('preferences.value_key'))` of that store: set its `key` to `null`, or its `refuses` to `true`. Such a test waits half a second at its start, while the store is read again.

```dart
setUp(
  () => Preferences.initialize(
    storage: MemoryPreferencesStorage(),
    keys: MemoryKeyStore(),
  ),
);
```

### Edge cases

- **Setting the default value while nothing is kept** keeps nothing: `isStored` stays `false`. If a later version changes the default value, that user gets the new one.
- **A value kept by an older version that cannot be read any more**, such as a text where an `int` is expected, an enum value renamed or removed, or an object whose fields changed, reads the default value. A nullable preference reads `null`. Nothing is deleted, so a later version that can read it again still finds it, until a `set`, a `reset` or `Preferences.store.clear()` replaces or deletes it, even a `set` of the value it reads.
- **A whole number kept where a `double` is expected** reads as a `double`. A `double` kept where an `int` is expected reads the default value.
- **A value out of the bounds declared since** reads as the nearest bound.
- **`double.nan`, `double.infinity` and `double.negativeInfinity`** are kept, as the texts `NaN`, `Infinity` and `-Infinity`. On a `PreferenceDouble` with a bound, `NaN` reads the default value.
- **`-0.0`** is kept as `-0.0` and reads back with its sign. Although `-0.0 == 0.0` in Dart, setting one over the other writes and emits, and `-0.0` set on a default of `0.0` is kept.
- **An `int` keeps its 64 bits** on a phone and a desktop, from `-9223372036854775808` to `9223372036854775807`. On the web a number is a `double`, exact only up to 2^53 - 1: `set` and `update` throw a `PreferenceIntPrecisionError` beyond `±9007199254740991`, before anything is written, rather than keep a rounded number. Keep a larger number, such as an id from a server, as a `String`.
- **Two preferences of the same type on the same key** share what is kept. Each one still reads its own default value while nothing is kept.
- **An `update` that gives back the value now**, such as a number already at its `max` plus one, writes nothing and emits nothing.
- **Very long texts and keys outside ASCII** are kept as they are.
- **`Preferences.initialize()` called twice with two storages** loads the first one only.
- **`Preferences.initialize()` called before `Preferences.dispose()` completed** loads once the release is done, so `unawaited(Preferences.dispose())` followed by `await Preferences.initialize()` ends loaded.
- **An encrypted preference never written** reads its default value, and the key store is never asked for a key.
- **`Preferences.dispose()` with writes still running** does not wait for them. A write the storage already started is kept, and a write still waiting behind it returns `false`. Await your writes before you release the preferences.
- **A listener that writes back the value it is given** can be given a value older than the last write, because a stream delivers its values after the write that made them. Compare with `value` before you write, or write only on a change made by the user.
- **A write asked for while an `update` computes its value**, such as a `set` called in its change, runs after that `update`.
- **An encrypted value kept while the key store refuses the key** is deleted by a `reset` or a `clear`, so a sign-out does not leave it to come back at a later launch.
- **A write the storage refuses** returns `false`, leaves the value as it was and emits nothing. The writes after it run as usual.
- **The writes run in the order you asked for them.** `update((count) => count + 1)` called twice without waiting counts two, and of two `set` calls started together, the second one wins.

### FAQ

#### Why not a map of keys?

With a map of keys, you write the key and the type at each read, and you await the storage before the first one. Here each preference is declared once and typed, the values are loaded with the rest of the app, the reads are synchronous, and every preference is a stream you can follow. The values are also encrypted, in the database the rest of the app already uses, and a preference declared with `encrypted: true` is encrypted a second time with a key of its own.

#### Can I change the key of a preference?

Not once the app is published. A new key reads the default value on every device, as if the user had never set it. Keep the old key, or declare the new preference and copy the old value into it once.

#### Can I read a preference in the `init()` of a service?

Yes. `FiberServices.initialize()` loads every preference before the first `init()`.

#### Why does my preference throw a PreferencesNotInitializedError?

It was read before `Preferences.initialize()` (or `FiberServices.initialize()`) completed, or after `Preferences.dispose()`. In a test, load the preferences in `setUp`.

### Main classes

| Name | What it is |
|---|---|
| `Preference<T>` and its subclasses | Typed, observable preferences stored in database, one class per type and its `OrNull` twin. |
| `PreferenceKey` | The key of a preference, a `String` typed as one. |
| `PreferenceNullable<T>` | What the `OrNull` classes share, to name any of them at once, with `hasValue` and `isNull`. |
| `Preferences` | `initialize()`, `dispose()`, `isInitialized` and `store`. |
| `PreferencesStore` | Every preference at once: `keys`, `contains`, `reset`, `clear`, `issues`. |
| `KeyedPreference` | A preference as the store knows it, by its key. |
| `PreferenceCodec<T>`, `PreferenceToJson<T>`, `PreferenceFromJson<T>` | How a value becomes JSON and back. |
| `PreferencesStorage`, `MemoryPreferencesStorage` | Where the values are kept, and the storage in memory for tests. |
| `MemoryKeyStore` | The key store in memory for the tests of encrypted preferences, from database. |
| `PreferenceSetupError` | The mistakes of declaration found at run time. |
| `PreferenceEncryptionIssue` | What kept an encrypted value from being read, in `Preferences.store.issues`. |

### How the code is organized

`lib/fiber_services.dart` exports what an app uses of the preferences. The generator of [database](../../../packages/database/README.md) writes `lib/gen/database/preferences.tables.g.dart`, the table, and `lib/gen/database/preferences.schema.g.dart`, its history; both are committed and never edited. Everything else is under `lib/src/preferences/`:

```
lib/src/preferences/
  preferences.dart             Preferences: initialize, dispose, store
  preference/                  what an app declares
    preference.dart            Preference<T>: read, follow, write one value
    preference_key.dart        the key of a preference
    keyed_preference.dart      a preference as the store knows it
    preference_nullable.dart   what the OrNull preferences share
    preference_boolean.dart    the typed preferences, each next to its OrNull twin, with the
                               enumeration and object ones beside it
    numbers/                   PreferenceInt, PreferenceDouble, their OrNull twins, their bounds
    text/                      PreferenceString, PreferenceStringList and their OrNull twins
    time/                      PreferenceDateTime, PreferenceDuration and their OrNull twins
  codecs/                      a value turned into JSON and back, one codec per type
  store/                       PreferencesStore: every value in memory, the writes in order
  encryption/                  the encrypted values, and the issues of a load
  errors/                      the setup errors
  storage/                     PreferencesStorage, the storage on the database and the one in memory
  database/                    the model of the table, and the only class that reads and writes it
```

A read never touches the storage. A write is saved to the storage first, then reaches the value in memory and the streams.

The tests follow the same layout under `test/src/preferences/`, `test/scenarios/preferences/` runs the preferences on a real database, and `test/support/preferences/` holds the helpers they share.

### Related packages

- [database](../../../packages/database/README.md) keeps the table of the values, encrypted, and generates it from its model.
- [observable](../../../packages/core/observable/README.md) gives every preference its `value` and its `stream`.

## What the build reports

The builder checks your services while it reads them. Each problem stops the build with a message that names the class and says what to change:

| Situation | What the message asks |
|---|---|
| A `@Service` class neither extends nor implements `ServiceImpl` | The declaration to write, `extends ServiceImpl`. |
| The class is private or abstract | Annotate a public class that can be built. |
| No public unnamed constructor | Add one: the builder creates the service with it. |
| The class declares a `create()` | Use a constructor and read what you await in `init()`. |
| A required parameter matches no `@Service` | Annotate the class that provides it, or make the parameter optional. |
| Services need each other | The cycle, as `A needs B needs A`. |
| Two services are read as the same type | Make one of them implement another abstract class. |
| A lazy service overrides `init()` | Move that work elsewhere, or remove `lazy`. |
| A lazy service has an `order` | Remove `order`: `Services.initialize()` does not create it. |
| A service has a smaller `order` than a service it needs | The orders to give each of them. |
| An internal service has a `name` | Remove `name`: there is no getter to name. |
| An internal lazy service that no service needs | Give it to a constructor, or remove `internal` or `lazy`. |
| A `name` that is not lowerCamelCase | Rename it. |
| Two getters of one group get the same name | Rename one, with `@Service(name: ...)` for a service. |
| A folder that does not start with a letter, or a first folder named `fiber` | Rename the folder. |
| Two folders that give the same class, such as `app_sync/` and `app/sync/` | Rename one of them. |
| A generic `@Service` class | Give it no type parameter: the builder cannot choose them. |
| Two types of the same name, from two libraries, both written in the generated file | Rename one of them. |
| A type of a service named like a type the generated file uses, such as `LogOptions` or `AppServices` | Rename it. |
| A service outside the `root` folder | Move it, or change `root`. |

At run time, the mistakes of setup throw a `ServiceSetupError` that says what to write:

- `ServicesNotInitializedError`: a service was read before `FiberServices.initialize()` (or `Services.initialize()` in a test), or after `dispose()`;
- `ServiceAlreadyRegisteredError`: a service is already there, call `Services.dispose()` first;
- `ServiceNotRegistrableError`: `Services.register<T>()` with a type no service is read as;
- `ServiceCycleError`: a lazy service reads itself while it is created.

## Edge cases

These are the corners we tested on purpose, and what happens there. None of them is a bug: this is how the package is meant to behave.

### The builder

- **No service at all.** The builder writes no file. A services package that has no service yet has no `FiberServices` to call: add a first service, even an empty one.
- **A service in a part.** It is found. Its getter follows the folder of the library file, not the folder of the part.
- **A service read as a generic interface.** `UserRepository implements Repository<User>` is read as `Repository<User>`, and the generated file imports the library of `User` too.
- **Two getters that would share a private field.** A root service named `appSyncRequest` and `Services.app.sync.request` would both live in `_appSyncRequest`. The second one gets `_appSyncRequest2`. You never see it, since the getters keep their names.
- **A dependency on a type of the same name as a service, from another library.** It is not matched to that service. If the parameter is required, the build stops and names both libraries.
- **An annotation written through a constant of another library**, such as `const service = Service();` then `@service`, is not seen: the builder reads the text of each file before it resolves it. Write `@Service()` as it is. An import prefix, as in `@app.Service()`, works.
- **`@Service()` on an enum, a mixin or an extension type.** The analyzer warns, and the builder ignores it.
- **A service that implements two interfaces** is read as its own class, since the builder cannot choose. Ask for the class in the constructors, or make one of the interfaces its abstract superclass.
- **A file outside `lib/`** is never read, so a `@Service()` in `test/` gives nothing.
- **A service deleted or renamed** disappears from `Services` at the next build. The services that asked for it stop the build until you change their constructors.

### The start and the release

- **A service whose `init()` throws.** `Services.initialize()` releases the services that already started, the last started first, empties every getter and throws the error. The service that threw is not released: release what its `init()` started before it throws. A later call starts from scratch. Through `FiberServices.initialize()`, the preferences, `Analytika` and `Log` are released too, `FiberServices.isInitialized.value` stays `false`, and a later call tries again.
- **A constructor that throws** behaves the same way.
- **`Services.initialize()` called twice.** While the first call runs, the second one completes with it. Once it ran, the second one throws a `ServiceAlreadyRegisteredError` before it creates anything. The same goes after a `Services.register()`.
- **`Services.dispose()` while `Services.initialize()` runs.** It waits for the start, then releases everything.
- **`dispose()` twice, or before any start.** Nothing happens.
- **A service whose `dispose()` throws.** The other services are still released, and so are the preferences, `Analytika` and `Log` through `FiberServices.dispose()`. The first error is thrown once everything ran.
- **A service whose `init()` reads a lazy service through its getter.** The lazy service is created then, so the services it needs must already be started. The builder only sees the needs of the constructors, so give the reader a larger `order` when it does this.
- **A slow `init()`.** The start waits for it, and the services of the same stage run meanwhile.

### The preferences

The edge cases of the preferences themselves are in [Preferences](#edge-cases-1).

## How the code is organized

A few words mean one thing everywhere in the code:

| Word | Means |
| --- | --- |
| service | A class annotated with `@Service()` that extends or implements `ServiceImpl`. The app has one of each. |
| type it is read as | The abstract superclass of a service, else its only interface, else its own class. A parameter of that type receives the service. |
| getter | How the app reads a service, such as `Services.app.localization`. |
| facade | The generated class of one folder: `Services` for the root, `AppServices` for `app/`. Its getters are the services and the sub-folders of that folder. |
| slot | The private field of `Services` that holds one service, a `ServiceSlot`. |
| scope | The `ServiceScope` that hands out the slots and releases the services, the last created first. |
| create | Call the constructor of a service. |
| start | Create a service and await its `init()`. |
| release | Call the `dispose()` of a service, or of `Log`, `Analytika`, the preferences and the jobs. |
| lazy | Created the first time its getter is read, rather than by `Services.initialize()`. |
| internal | Given to the services that need it, with no getter. |
| order | The number of `@Service(order:)`, `0` when it has none: every `init()` of a smaller order completes before any of a larger one starts. |
| stage | The services `Services.initialize()` starts together, since none of them needs another. |
| spec | What the first pass of the builder reads of a service or of a parameter, saved as JSON for the second pass. |

`lib/src/` of fiber_services is sorted by family, then by what each part is:

```
service/          @Service and ServiceImpl, the base of every service
  scope/          what the generated Services runs on: ServiceScope, ServiceSlot, CreatedService,
                  their callbacks, releaseAll
  errors/         the sealed ServiceSetupError
  startup/        ServicesStartup, which the generated FiberServices runs, its StartupPlan,
                  and the link that adds the breadcrumbs of Analytika to the errors of Log
device/           Daemon, the device, read by the native code, and the device handed to log,
                  the analytics and the jobs in adapters/: see Daemon above
jobs/             Jobs, the queue of @Job tasks and its tables: see Jobs above
preferences/      Preferences, the typed values and their table: see Preferences above
testing/          the helpers of lib/testing.dart, with those of the queue in jobs/
tooling/          what only runs at build time, never imported by the families above
  build/          the build and watch commands of `dart run fiber_services:build`
  jobs/           the code generator of the registry of the jobs
  services/       the two passes, ServiceCollector and ServicesBuilder, and the names of Dart
    models/       ServiceSpec, DependencySpec, TypeReference and TypeKey: what the first pass saves
    reading/      ServiceReader, ServiceClass and ServiceOptions: a @Service class read with the
                  analyzer, and the sealed ServiceDeclarationError
    graph/        ServiceGraph, ServiceIndex and ServiceNeeds: the parameters matched to services,
                  sorted and cut into stages, and the sealed ServiceGraphError
    writing/      writeServices and its parts: the imports, the slots, Services and its
                  CreationWriter, the facades of the folders, FiberServices, and the sealed
                  GeneratedNameError
```

Every mistake the builder finds is a class of one of three sealed families, by the step that finds it: `ServiceDeclarationError` while a class is read, `ServiceGraphError` once every service is known, and `GeneratedNameError` when two names would meet in the generated file.

The generated file imports `src/service/scope/service_scope.dart` and `src/service/startup/services_startup.dart`, so those two paths stay where they are: moving them means generating every services package again.

`test/src/` follows the same tree, `test/support/` holds the helpers of the daemon, of the jobs and of the preferences, and `test/scenarios/` holds the end-to-end cases: the builder run on real files with the real analyzer, and the generated startup run with the real database, `Log`, `Analytika` and preferences.

## FAQ

### How is this different from get_it and injectable?

The ideas will feel familiar, and you write less:

- **No registration code.** With get_it you call `registerSingleton` for each service, in the right order. Here the annotation is enough.
- **No lookup by type.** `getIt<NetworkService>()` searches a map at run time. `Services.device.network` is a plain getter, and your editor lists the services of each folder.
- **The graph is checked at build time.** A missing service or a cycle stops the build, not the app on a user's phone.
- **Async start without ceremony.** `init()` is awaited before anyone reads the service, and the independent ones run in parallel.
- **The same tools for tests.** `Services.register<T>(service: fake)` plays the role of registering a fake in get_it, through the same getters as the app.

`lazy` is close to `@lazySingleton`, and `internal` keeps a service visible to the other services only, which get_it has no notion of.

### Can I read a service from a widget or a ViewModel?

Yes. `Services` is a set of static getters, so you read `Services.app.localization` anywhere once `FiberServices.initialize()` completed. Read the interface the getter returns, not the implementation.

### I get a ServicesNotInitializedError. What did I miss?

Something read a service before `await FiberServices.initialize()` completed in `main`, or after `FiberServices.dispose()`. In a test, start the services (or register a fake) before the code under test runs.

### Two of my services must start one after the other, but neither needs the other. What do I do?

Give the first one a smaller `order`, for example `@Service(order: -1)`. Every `init()` of a smaller order completes before any `init()` of a larger order starts.

### Why is my service missing from Services?

Either it is `internal`, which is the point of that option, or its file is outside the `root` folder the builder reads, or the builder has not run since you added it. Run `dart run fiber_services:build` again, or keep `dart run fiber_services:watch` running.

### Do I have to dispose of my services myself?

No. `FiberServices.dispose()` releases every service that overrides `dispose()`, the last created first. A lazy service that was never read was never created, so it is never released either.

## Reference

| Name | What it is |
|---|---|
| `@Service()` | Marks a class as a service, with `name`, `lazy`, `order` and `internal`. |
| `ServiceImpl` | The base of every service: `init()`, `dispose()`, and the `log`, `analytika`, `preferences` and `daemon` getters. |
| `Services` (generated) | `initialize()`, `dispose()`, `register<T>()`, `isInitialized` (an `Observable<bool>`), and one group per folder. |
| `FiberServices` (generated) | `initialize()`, `dispose()` and `isInitialized`, an `Observable<bool>`, for the whole service layer. |
| `Preference<T>` and its subclasses | Typed, observable preferences stored in database: see [Preferences](#preferences). |
| `Preferences` | `initialize()` and `dispose()` of the preferences alone, for tests. |
| `PreferencesStore` | Every preference at once, from `Preferences.store`. |
| `MemoryPreferencesStorage` | Preferences kept in memory, for tests. |
| `ServiceSetupError`, `PreferenceSetupError` | The setup mistakes found at run time. |
| `Jobs`, `@Job`, `JobTask` and the other names of the [jobs](#jobs) | The persistent queue of the app, started by `FiberServices.initialize()`. |
| `startJobsForTest`, `JobsTestClock`, `FakeJobRequirements` | The queue in a test, from `package:fiber_services/testing.dart`. |
| `jobsBuilder`, `servicesBuilder`, `serviceCollector` | The builders of `package:fiber_services/builder.dart`. |

service_core also re-exports [log](../../../packages/core/log/README.md), [analytika](../../../packages/shared/analytika/services/README.md) and [observable](../../../packages/core/observable/README.md), so a service uses them without importing them. It exports `Daemon` and the types of the device too: the `daemon` getter of `ServiceImpl` is how the rest of the app reaches the device.
