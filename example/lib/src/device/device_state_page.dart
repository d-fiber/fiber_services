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

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services_example/src/device/read_once_line.dart';
import 'package:fiber_services_example/src/device/watched_line.dart';
import 'package:flutter/material.dart';

/// A page that watches the network, the battery and the thermal state, and
/// reads the app and the hardware once, again at each tap on refresh.
final class DeviceStatePage extends StatefulWidget {
  /// Creates the page.
  const DeviceStatePage({super.key});

  @override
  State<DeviceStatePage> createState() => _DeviceStatePageState();
}

final class _DeviceStatePageState extends State<DeviceStatePage> {
  final Daemon _daemon = Daemon.instance;
  late Future<AppInfo?> _app;
  late Future<DeviceHardware?> _hardware;

  @override
  void initState() {
    super.initState();
    _readIdentity();
  }

  void _readIdentity() {
    _app = _daemon.app.read();
    _hardware = _daemon.hardware.read();
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(
        title: const Text('daemon'),
        actions: [
          IconButton(
            tooltip: 'Read again',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(_readIdentity),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Watched', style: titleStyle),
          WatchedLine<DeviceNetwork>(
            part: _daemon.network,
            label: 'Network',
            describe: (network) =>
                '${network.kind?.name ?? 'unknown kind'}, '
                'online: ${network.isOnline}',
          ),
          WatchedLine<DeviceBattery>(
            part: _daemon.battery,
            label: 'Battery',
            describe: (battery) =>
                '${battery.state.name}, ${battery.level ?? '?'} %, '
                'power saving: ${battery.isPowerSaving}',
          ),
          WatchedLine<ThermalState>(
            part: _daemon.thermal,
            label: 'Thermal',
            describe: (thermal) => thermal.name,
          ),
          const SizedBox(height: 16),
          Text('Read once', style: titleStyle),
          ReadOnceLine<AppInfo>(
            future: _app,
            label: 'App',
            describe: (app) => '${app.name} ${app.fullVersion}',
          ),
          ReadOnceLine<DeviceHardware>(
            future: _hardware,
            label: 'Device',
            describe: (hardware) =>
                '${hardware.manufacturer} ${hardware.model}, '
                '${hardware.osName} ${hardware.osVersion}',
          ),
        ],
      ),
    );
  }
}
