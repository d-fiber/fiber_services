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

/// The state of the device the app runs on: the parts it follows, and the parts it reads once.
abstract interface class DeviceService {
  /// The network, or null until the device reports it.
  Observable<DeviceNetwork?> get network;

  /// The battery, or null until the device reports it.
  Observable<DeviceBattery?> get battery;

  /// The thermal state, or null until the device reports it.
  Observable<ThermalState?> get thermal;

  /// The name and the version of the app, or null where the device does not tell them.
  Future<AppInfo?> readApp();

  /// The maker, the model and the system of the device, or null where the device does not tell them.
  Future<DeviceHardware?> readHardware();
}

@Service()
final class DeviceServiceImpl extends ServiceImpl implements DeviceService {
  @override
  Observable<DeviceNetwork?> get network => readNetwork();

  @override
  Observable<DeviceBattery?> get battery => readBattery();

  @override
  Observable<ThermalState?> get thermal => readThermal();

  @override
  Future<AppInfo?> readApp() => readDaemonApp();

  @override
  Future<DeviceHardware?> readHardware() => readDaemonHardware();
}

extension on DeviceServiceImpl {
  Observable<DeviceNetwork?> readNetwork() => daemon.network;

  Observable<DeviceBattery?> readBattery() => daemon.battery;

  Observable<ThermalState?> readThermal() => daemon.thermal;

  Future<AppInfo?> readDaemonApp() => daemon.app.read();

  Future<DeviceHardware?> readDaemonHardware() => daemon.hardware.read();
}
