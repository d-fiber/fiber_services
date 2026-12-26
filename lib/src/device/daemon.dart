// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:fiber_services/src/device/follow/daemon_event.dart';
import 'package:fiber_services/src/device/follow/daemon_part.dart';
import 'package:fiber_services/src/device/follow/daemon_subscription.dart';
import 'package:fiber_services/src/device/follow/network_part.dart';
import 'package:fiber_services/src/device/model/daemon_topic.dart';
import 'package:fiber_services/src/device/model/device_family.dart';
import 'package:fiber_services/src/device/model/device_state.dart';
import 'package:fiber_services/src/device/model/identity/app_info.dart';
import 'package:fiber_services/src/device/model/identity/device_hardware.dart';
import 'package:fiber_services/src/device/model/interaction/device_audio.dart';
import 'package:fiber_services/src/device/model/interaction/device_peripherals.dart';
import 'package:fiber_services/src/device/model/interaction/device_window.dart';
import 'package:fiber_services/src/device/model/network/device_network.dart';
import 'package:fiber_services/src/device/model/power/device_battery.dart';
import 'package:fiber_services/src/device/model/power/thermal_state.dart';
import 'package:fiber_services/src/device/model/resources/device_cpu.dart';
import 'package:fiber_services/src/device/model/resources/device_memory.dart';
import 'package:fiber_services/src/device/model/resources/device_storage.dart';
import 'package:fiber_services/src/device/model/settings/device_access.dart';
import 'package:fiber_services/src/device/model/settings/device_accessibility.dart';
import 'package:fiber_services/src/device/model/settings/device_region.dart';
import 'package:fiber_services/src/device/network/network_control.dart';
import 'package:fiber_services/src/device/network/network_monitor.dart';
import 'package:fiber_services/src/device/platforms/native/platform_sources.dart'
    if (dart.library.js_interop) 'package:fiber_services/src/device/platforms/web/platform_sources.dart';
import 'package:fiber_services/src/device/sources/device_source.dart';
import 'package:fiber_services/src/device/sources/event_source.dart';
import 'package:fiber_services/src/device/topics/topic_hub.dart';
import 'package:flutter/foundation.dart';

/// The device this app runs on: its network, battery, storage, window and
/// more, plus a few events like a shake.
///
/// Use it when the app adapts to the device: wait for Wi-Fi before a large
/// upload, postpone work when the battery is low, simplify a layout when the
/// text is large. Every part is an `Observable` read the same way: `value`
/// for the last state known, `stream` for each change, `read()` to ask the
/// device now. A part costs nothing until someone touches it, and nothing
/// has to be set up in `main`.
///
/// ```dart
/// final class SyncService {
///   SyncService(this._daemon);
///
///   final Daemon _daemon;
///
///   Stream<bool> get canSync => _daemon.network.stream
///       .map((network) => network.isOnline && network.isMetered != true);
///
///   Future<bool> isOnBattery() async =>
///       !((await _daemon.battery.read())?.isPluggedIn ?? true);
/// }
///
/// SyncService(Daemon.instance);
/// ```
///
/// A value is only reported on a family of systems (phones, desktops, web)
/// where it means the same thing on every system; elsewhere it is `null`.
/// Each part below says where it is reported, and its `isSupported` tells
/// it at run time.
final class Daemon {
  /// The device this app runs on.
  static final Daemon instance = Daemon._platform();
  final TopicHub _hub;
  final NetworkMonitor _monitor;
  final EventSource _shakeSource;
  final EventSource _clockSource;
  final EventSource _wakeSource;

  /// The network the device uses: whether the internet answers and how far
  /// ([DeviceNetwork.reachability]), everywhere; whether it is metered or
  /// constrained, on phones and desktops; its kind, on phones only; its
  /// speed, from the requests the app reports with [NetworkPart.report].
  late final NetworkPart network = NetworkPart(hub: _hub, monitor: _monitor);

  /// The battery: level, charge state, power saving. Phones and desktops.
  late final DaemonPart<DeviceBattery> battery = DaemonPart(
    topic: .battery,
    select: (state) => state.battery,
    hub: _hub,
    families: DeviceFamily.native,
  );

  /// The window of a desktop app: maximized, full screen, minimized.
  /// Desktops only.
  late final DaemonPart<DeviceWindow> window = DaemonPart(
    topic: .window,
    select: (state) => state.window,
    hub: _hub,
    families: const {DeviceFamily.desktop},
  );

  /// The storage of the app: free and total space, rounded to 100 MiB. On
  /// the web, the quota of the site.
  late final DaemonPart<DeviceStorage> storage = DaemonPart(
    topic: .storage,
    select: (state) => state.storage,
    hub: _hub,
    families: DeviceFamily.all,
  );

  /// How hot the phone is, to do less work when it heats up. Android 10 and
  /// later, iOS.
  late final DaemonPart<ThermalState> thermal = DaemonPart(
    topic: .thermal,
    select: (state) => state.thermal,
    hub: _hub,
    families: const {DeviceFamily.phone},
  );

  /// The app: name, id, version and build number everywhere, sandbox and
  /// elevation on desktops. It never changes while the app runs.
  late final DaemonPart<AppInfo> app = DaemonPart(
    topic: .identity,
    select: (state) => state.app,
    hub: _hub,
    families: DeviceFamily.all,
  );

  /// The device and its system: maker, model, system name and version.
  /// Phones and desktops; [DeviceHardware.unknown] on the web.
  late final DaemonPart<DeviceHardware> hardware = DaemonPart(
    topic: .identity,
    select: (state) => state.hardware,
    hub: _hub,
    families: DeviceFamily.native,
  );

  /// The media volume. Phones only.
  ///
  /// On Android, a press of the volume buttons is only seen when an output
  /// is plugged in or removed, or when the app comes back to the foreground.
  late final DaemonPart<DeviceAudio> audio = DaemonPart(
    topic: .audio,
    select: (state) => state.audio,
    hub: _hub,
    families: const {DeviceFamily.phone},
  );

  /// The memory: total bytes, the bytes the app can still use and the
  /// warnings of the system, on phones and desktops.
  late final DaemonPart<DeviceMemory> memory = DaemonPart(
    topic: .memory,
    select: (state) => state.memory,
    hub: _hub,
    families: DeviceFamily.native,
  );

  /// Whether the user asked apps to use less data: Data Saver on Android,
  /// Low Data Mode on iOS. Phones only.
  late final DaemonPart<bool> isDataSaverOn = DaemonPart(
    topic: .dataSaver,
    select: (state) => state.isDataSaverOn,
    hub: _hub,
    families: const {DeviceFamily.phone},
  );

  /// The time zone id (`Europe/Paris`) and the units of the user's region.
  /// Everywhere.
  late final DaemonPart<DeviceRegion> region = DaemonPart(
    topic: .region,
    select: (state) => state.region,
    hub: _hub,
    families: DeviceFamily.all,
  );

  /// Whether the screen can show HDR content (Android, iOS 16 and later).
  /// Phones only.
  late final DaemonPart<bool> isHdrOn = DaemonPart(
    topic: .hdr,
    select: (state) => state.isHdrOn,
    hub: _hub,
    families: const {DeviceFamily.phone},
  );

  /// Whether a keyboard, a mouse or a game controller is connected, to
  /// offer shortcuts or hover effects. Phones only.
  late final DaemonPart<DevicePeripherals> peripherals = DaemonPart(
    topic: .peripherals,
    select: (state) => state.peripherals,
    hub: _hub,
    families: const {DeviceFamily.phone},
  );

  /// The accessibility settings: every one of them on phones, the text size
  /// only on the web. Never on desktops.
  late final DaemonPart<DeviceAccessibility> accessibility = DaemonPart(
    topic: .accessibility,
    select: (state) => state.accessibility,
    hub: _hub,
    families: const {DeviceFamily.phone, DeviceFamily.web},
  );

  /// Whether notifications are allowed and the phone has a passcode, never
  /// asking the user. Phones only.
  late final DaemonPart<DeviceAccess> access = DaemonPart(
    topic: .access,
    select: (state) => state.access,
    hub: _hub,
    families: const {DeviceFamily.phone},
  );

  /// The processor: cores, model, architecture and load. Desktops only.
  late final DaemonPart<DeviceCpu> cpu = DaemonPart(
    topic: .cpu,
    select: (state) => state.cpu,
    hub: _hub,
    families: const {DeviceFamily.desktop},
  );

  /// Each change of the time or the time zone, to reschedule what depends
  /// on the clock. Phones only.
  late final DaemonEvent clockChanges = DaemonEvent(source: _clockSource, families: const {DeviceFamily.phone});

  /// Each wake-up of the device from sleep, to refresh stale data: a
  /// computer waking up on desktops, a page restored or resumed by the
  /// browser on the web.
  late final DaemonEvent wakes = DaemonEvent(
    source: _wakeSource,
    families: const {DeviceFamily.desktop, DeviceFamily.web},
  );

  /// Each shake of the phone, to open a feedback form for instance. Phones
  /// only.
  late final DaemonEvent shakes = DaemonEvent(source: _shakeSource, families: const {DeviceFamily.phone});

  Daemon._({
    required DeviceSource source,
    required NetworkControl networkControl,
    required EventSource shakeSource,
    required EventSource clockSource,
    required EventSource wakeSource,
    MonotonicClock? clock,
  }) : this._monitored(
         monitor: NetworkMonitor(source: source, control: networkControl, clock: clock),
         shakeSource: shakeSource,
         clockSource: clockSource,
         wakeSource: wakeSource,
       );

  Daemon._monitored({
    required NetworkMonitor monitor,
    required this._shakeSource,
    required this._clockSource,
    required this._wakeSource,
  }) : _hub = TopicHub(monitor),
       _monitor = monitor;

  /// A device read from [source], for the tests of this package. The
  /// network checks go to [networkControl], and the network is timed by
  /// [clock] when given.
  @visibleForTesting
  factory Daemon.withSource({
    required DeviceSource source,
    EventSource? shakeSource,
    EventSource? clockSource,
    EventSource? wakeSource,
    NetworkControl networkControl = const SilentNetworkControl(),
    Duration Function()? clock,
  }) => Daemon._(
    source: source,
    networkControl: networkControl,
    shakeSource: shakeSource ?? silentEvents,
    clockSource: clockSource ?? silentEvents,
    wakeSource: wakeSource ?? silentEvents,
    clock: clock,
  );

  /// The device read from the native code, the browser and Flutter.
  factory Daemon._platform() => Daemon._(
    source: createDeviceSource(),
    networkControl: createNetworkControl(),
    shakeSource: createShakeSource(),
    clockSource: createClockSource(),
    wakeSource: createWakeSource(),
  );

  /// Every part followed through [follow] or a stream, the others `null`.
  ///
  /// `null` while nothing is followed.
  DeviceState? get state => _hub.state;

  /// The topics someone follows now.
  List<DaemonTopic> get followedTopics => [..._hub.followed];

  /// Follows several [topics] at once, calling [onChange] when one of them
  /// changes, until [DaemonSubscription.cancel].
  ///
  /// Use it when the set of parts you need changes over time; the topics of
  /// the subscription can be changed later, and
  /// [DaemonSubscription.changedTopics] says which ones moved. For one part,
  /// its `stream` is simpler.
  ///
  /// ```dart
  /// final subscription = Daemon.instance.follow(
  ///   topics: {DaemonTopic.network, DaemonTopic.battery},
  ///   onChange: () => print(Daemon.instance.state?.battery),
  /// );
  /// subscription.topics = {DaemonTopic.network};
  /// subscription.cancel();
  /// ```
  DaemonSubscription follow({required Set<DaemonTopic> topics, required VoidCallback onChange}) =>
      DaemonSubscription(hub: _hub, topics: topics, onChange: onChange);

  /// Makes every part and subscription report [state] instead of the real
  /// device, for tests; `null` goes back to the device.
  ///
  /// A part [state] leaves `null` reads `null`, even if an earlier override
  /// or the device gave it a value. Removing the override forgets the
  /// values it set and reads the followed parts from the device again.
  /// Remove it in the tear-down, since [instance] outlives the test. It
  /// does nothing outside debug builds.
  ///
  /// ```dart
  /// Daemon.instance.debugOverride(const DeviceState(...));
  /// addTearDown(() => Daemon.instance.debugOverride(null));
  /// ```
  void debugOverride(DeviceState? state) {
    if (!kDebugMode) return;
    _hub.debugOverride(state);
  }

  /// Makes the device report [network] and nothing else, for tests of
  /// what depends on the network only.
  ///
  /// It is [debugOverride] with an unknown app and hardware.
  /// `FiberServices.reset()` removes it; a test that starts no services
  /// removes it in its tear-down with `debugOverride(null)`.
  ///
  /// ```dart
  /// Daemon.instance.debugNetwork(DeviceNetwork.testCellular);
  /// ```
  @visibleForTesting
  void debugNetwork(DeviceNetwork network) =>
      debugOverride(DeviceState(app: AppInfo.unknown, hardware: DeviceHardware.unknown, network: network));

  /// Removes any override and forgets every value and what the network
  /// learnt from the requests, as if the app had just started, for tests
  /// sharing [instance]. What is followed stays followed and is read again.
  ///
  /// ```dart
  /// tearDown(Daemon.instance.debugReset);
  /// ```
  void debugReset() {
    _monitor.debugReset();
    _hub.debugReset();
  }

  /// Stops following the device and ends every stream, for tests that create
  /// their own device with [Daemon.withSource]. The device does nothing
  /// afterwards.
  @visibleForTesting
  void dispose() {
    _monitor.dispose();
    _hub.dispose();
    for (final part in <DaemonPart<Object>>[
      network,
      battery,
      window,
      storage,
      thermal,
      app,
      hardware,
      audio,
      memory,
      isDataSaverOn,
      region,
      isHdrOn,
      peripherals,
      accessibility,
      access,
      cpu,
    ]) {
      part.close();
    }
    for (final event in [clockChanges, wakes, shakes]) {
      event.close();
    }
  }
}
