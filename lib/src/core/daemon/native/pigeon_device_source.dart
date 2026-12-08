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

import 'package:fiber_services/src/core/daemon/hub/topic_mask.dart';
import 'package:fiber_services/src/core/daemon/model/daemon_topic.dart';
import 'package:fiber_services/src/core/daemon/model/device_state.dart';
import 'package:fiber_services/src/core/daemon/model/identity/app_info.dart';
import 'package:fiber_services/src/core/daemon/model/identity/device_hardware.dart';
import 'package:fiber_services/src/core/daemon/model/network/device_network.dart';
import 'package:fiber_services/src/core/daemon/model/power/thermal_state.dart';
import 'package:fiber_services/src/core/daemon/native/bridge/lifecycle.g.dart';
import 'package:fiber_services/src/core/daemon/native/identity/device_identity.dart';
import 'package:fiber_services/src/core/daemon/native/identity/native_identity.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_access.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_audio.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_battery.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_cpu.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_data_saver.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_hdr.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_memory.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_network.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_part.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_peripherals.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_region.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_storage.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_thermal.dart';
import 'package:fiber_services/src/core/daemon/native/parts/native_window.dart';
import 'package:fiber_services/src/core/daemon/native/platform_call.dart';
import 'package:fiber_services/src/core/daemon/network/network_control.dart';
import 'package:fiber_services/src/core/daemon/source/device_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads the device from the native code of the plugin, one bridge per
/// part.
///
/// A part is created the first time its topic is read or watched, so a
/// part nobody uses costs nothing. A new part is one more `NativePart`
/// below, added to [_partOf] and to [_state].
@internal
final class PigeonDeviceSource implements DeviceSource, NetworkControl {
  final BinaryMessenger? _messenger;
  final NativeIdentity _identity;
  final LifecycleHostApi _lifecycle;
  late final NativeNetwork _network = NativeNetwork(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeBattery _battery = NativeBattery(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeWindow _window = NativeWindow(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeStorage _storage = NativeStorage(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeThermal _thermal = NativeThermal(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeAudio _audio = NativeAudio(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeMemory _memory = NativeMemory(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeDataSaver _dataSaver = NativeDataSaver(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeRegion _region = NativeRegion(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeHdr _hdr = NativeHdr(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativePeripherals _peripherals = NativePeripherals(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeAccess _access = NativeAccess(
    messenger: _messenger,
    onChanged: _report,
  );
  late final NativeCpu _cpu = NativeCpu(
    messenger: _messenger,
    onChanged: _report,
  );

  /// The topics watched now, one bit per topic.
  int _watchedMask = 0;

  /// The parts created so far, one bit per topic.
  int _createdMask = 0;
  ValueChanged<DeviceState>? _onChange;

  /// The app and the hardware once read. `null` means the platform has no
  /// native code, so every read is `null`.
  DeviceIdentity? _knownIdentity;

  /// The reset of the observers a previous isolate left running, sent once
  /// before the first listen.
  Future<void>? _reset;

  /// A source on the default messenger, or on [messenger] in the tests.
  PigeonDeviceSource([BinaryMessenger? messenger])
    : _messenger = messenger,
      _identity = NativeIdentity(messenger),
      _lifecycle = LifecycleHostApi(binaryMessenger: messenger);

  @override
  Future<DeviceState?> read(Set<DaemonTopic> topics) async {
    final identity = _knownIdentity ??= await _identity.read();
    if (identity == null) return null;
    await Future.wait([
      for (final topic in topics)
        if (_partOf(topic) case final part?) part.refresh(),
    ]);
    return _state(maskOf(topics));
  }

  @override
  Future<void> listen({
    required Set<DaemonTopic> topics,
    required ValueChanged<DeviceState> onChange,
  }) async {
    _onChange = onChange;
    final mask = maskOf(topics);
    final started = mask & ~_watchedMask;
    final stopped = _watchedMask & ~mask;
    _watchedMask = mask;
    if (started != 0) {
      await (_reset ??= guardPlatformCall(_lifecycle.reset));
    }
    await Future.wait([
      for (final topic in DaemonTopic.values)
        if (started & topic.bit != 0)
          if (_partOf(topic) case final part?) part.listen(true),
      for (final topic in DaemonTopic.values)
        if (stopped & topic.bit != 0)
          if (_partOf(topic) case final part?) part.listen(false),
    ]);
  }

  @override
  Future<void> setProbeUrl(Uri? url) => _network.setProbeUrl(url);

  @override
  Future<DeviceNetwork?> revalidate() => _network.revalidate();

  @override
  Future<void> confirm() => _network.confirm();

  void _report() {
    if (_watchedMask != 0) _onChange?.call(_state(_watchedMask));
  }

  /// The part of [topic], created on first use; `null` for a topic the
  /// native code does not carry.
  NativePart<Object, Object>? _partOf(DaemonTopic topic) {
    if (topic == .accessibility || topic == .identity) return null;
    _createdMask |= topic.bit;
    return switch (topic) {
      .network => _network,
      .battery => _battery,
      .window => _window,
      .storage => _storage,
      .thermal => _thermal,
      .audio => _audio,
      .memory => _memory,
      .dataSaver => _dataSaver,
      .region => _region,
      .hdr => _hdr,
      .peripherals => _peripherals,
      .access => _access,
      .cpu => _cpu,
      .accessibility || .identity => null,
    };
  }

  /// The state of the topics of [mask] as the parts last knew them. Only
  /// the parts already created are asked.
  DeviceState _state(int mask) {
    final known = mask & _createdMask;
    bool has(DaemonTopic topic) => known & topic.bit != 0;
    return DeviceState(
      network: has(.network) ? _network.value : null,
      battery: has(.battery) ? _battery.value : null,
      window: has(.window) ? _window.value : null,
      storage: has(.storage) ? _storage.value : null,
      thermal: (has(.thermal) ? _thermal.value : null) ?? ThermalState.unknown,
      audio: has(.audio) ? _audio.value : null,
      memory: has(.memory) ? _memory.value : null,
      dataSaver: has(.dataSaver) ? _dataSaver.value : null,
      region: has(.region) ? _region.value : null,
      hdr: has(.hdr) ? _hdr.value : null,
      peripherals: has(.peripherals) ? _peripherals.value : null,
      access: has(.access) ? _access.value : null,
      cpu: has(.cpu) ? _cpu.value : null,
      app: _knownIdentity?.app ?? AppInfo.unknown,
      hardware: _knownIdentity?.hardware ?? DeviceHardware.unknown,
    );
  }
}
