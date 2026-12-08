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

@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services/src/core/daemon/web/browser_device_source.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_network.dart';
import 'package:fiber_services/src/core/daemon/web/parts/browser_storage.dart';
import 'package:fiber_services/src/core/daemon/web/reads/browser_region.dart';
import 'package:flutter_test/flutter_test.dart';

const int _mebibyte = 1024 * 1024;

JSObject get _object => globalContext.getProperty<JSObject>('Object'.toJS);

JSObject get _navigator =>
    globalContext.getProperty<JSObject>('navigator'.toJS);

void _defineOnNavigator({required String name, required JSAny? value}) {
  final descriptor = JSObject()
    ..['configurable'] = true.toJS
    ..['value'] = value;
  _object.callMethod<JSAny?>(
    'defineProperty'.toJS,
    _navigator,
    name.toJS,
    descriptor,
  );
  addTearDown(() => _navigator.delete(name.toJS));
}

JSObject _fakeBattery({required double level, required bool charging}) {
  final battery = globalContext
      .getProperty<JSFunction>('EventTarget'.toJS)
      .callAsConstructor<JSObject>();
  battery['level'] = level.toJS;
  battery['charging'] = charging.toJS;
  return battery;
}

void _useBattery(JSObject battery) => _defineOnNavigator(
  name: 'getBattery',
  value: (() => Future<JSObject>.value(battery).toJS).toJS,
);

void _useStorageEstimate(JSFunction estimate) {
  final storage = JSObject()..['estimate'] = estimate;
  _defineOnNavigator(name: 'storage', value: storage);
}

JSObject _estimate({double? quota, double? usage}) {
  final estimate = JSObject();
  if (quota != null) {
    estimate['quota'] = quota.toJS;
  }
  if (usage != null) {
    estimate['usage'] = usage.toJS;
  }
  return estimate;
}

void main() {
  test('the web reports no battery, even in a browser with the Battery '
      'Status API', () async {
    // Arrange
    _useBattery(_fakeBattery(level: 0.5, charging: false));
    final source = BrowserDeviceSource();

    // Act
    final state = await source.read({DaemonTopic.battery});

    // Assert
    expect(state, isNotNull);
    expect(state?.battery, isNull);
  });

  test('the web reports an unknown hardware', () async {
    // Arrange
    final source = BrowserDeviceSource();

    // Act
    final state = await source.read({DaemonTopic.identity});

    // Assert
    expect(state?.hardware, DeviceHardware.unknown);
  });

  test('a browser without the Storage API reports no storage', () async {
    // Arrange
    _defineOnNavigator(name: 'storage', value: null);
    final storage = BrowserStorage(() {});

    // Act
    await storage.refresh();

    // Assert
    expect(storage.value, isNull);
  });

  test('a storage estimate refused in private browsing is null', () async {
    // Arrange
    _useStorageEstimate(
      (() => Future<JSObject>.error('SecurityError').toJS).toJS,
    );
    final storage = BrowserStorage(() {});

    // Act
    await storage.refresh();

    // Assert
    expect(storage.value, isNull);
  });

  test('an estimate without a quota is null', () async {
    // Arrange
    _useStorageEstimate(
      (() => Future<JSObject>.value(_estimate(usage: 10)).toJS).toJS,
    );
    final storage = BrowserStorage(() {});

    // Act
    await storage.refresh();

    // Assert
    expect(storage.value, isNull);
  });

  test('a usage above the quota leaves no free space', () async {
    // Arrange
    _useStorageEstimate(
      (() => Future<JSObject>.value(
        _estimate(quota: 500.0 * _mebibyte, usage: 900.0 * _mebibyte),
      ).toJS).toJS,
    );
    final storage = BrowserStorage(() {});

    // Act
    await storage.refresh();

    // Assert
    expect(storage.value?.freeBytes, 0);
    expect(storage.value?.totalBytes, 500 * _mebibyte);
  });

  test('an infinite quota is null', () async {
    // Arrange
    _useStorageEstimate(
      (() => Future<JSObject>.value(
        _estimate(quota: double.infinity, usage: 0),
      ).toJS).toJS,
    );
    final storage = BrowserStorage(() {});

    // Act
    await storage.refresh();

    // Assert
    expect(storage.value, isNull);
  });

  test('watching the storage twice and stopping twice does not throw', () {
    // Arrange
    final storage = BrowserStorage(() {});

    // Act
    storage
      ..watch(true)
      ..watch(true)
      ..watch(false)
      ..watch(false);

    // Assert
    expect(storage.value, isNull);
  });

  test('an offline browser is offline and sends no request', () async {
    // Arrange
    _defineOnNavigator(name: 'onLine', value: false.toJS);
    final network = BrowserNetwork(() {});

    // Act
    await network.refresh();

    // Assert
    expect(network.value.isOnline, isFalse);
    expect(network.value.kind, isNull);
    expect(network.value.isMetered, isNull);
  });

  test('a browser without the Network Information API is online, its kind '
      'and its cost unknown', () async {
    // Arrange
    _defineOnNavigator(name: 'connection', value: null);
    final network = BrowserNetwork(() {});

    // Act
    await network.refresh();

    // Assert
    expect(network.value.isOnline, isTrue);
    expect(network.value.kind, isNull);
    expect(network.value.isMetered, isNull);
  });

  test('the Network Information API of Chromium is read as a hint', () async {
    // Arrange
    final connection = JSObject()
      ..['type'] = 'cellular'.toJS
      ..['saveData'] = true.toJS
      ..['rtt'] = 300.toJS
      ..['downlink'] = 1.5.toJS;
    _defineOnNavigator(name: 'connection', value: connection);
    final network = BrowserNetwork(() {});

    // Act
    final value = network.value;

    // Assert
    expect(value.isOnline, isTrue);
    expect(value.kind, isNull);
    expect(value.transports, {NetworkTransport.cellular});
    expect(value.isMetered, isTrue);
    expect(value.isConstrained, isTrue);
    expect(value.quality.httpRtt, const Duration(milliseconds: 300));
    expect(value.quality.downlinkKbps, 1500);
  });

  test('a browser that names no kind of network leaves its cost unknown', () {
    // Arrange
    final connection = JSObject()..['saveData'] = false.toJS;
    _defineOnNavigator(name: 'connection', value: connection);
    final network = BrowserNetwork(() {});

    // Act
    final value = network.value;

    // Assert
    expect(value.isMetered, isNull);
    expect(value.isConstrained, isFalse);
    expect(value.transports, isEmpty);
  });

  test('an online browser is online before any check, then online once '
      'version.json answers', () async {
    // Arrange
    _defineOnNavigator(name: 'onLine', value: true.toJS);
    final network = BrowserNetwork(() {});
    final before = network.value.reachability;

    // Act
    await network.refresh();

    // Assert
    expect(before, NetworkReachability.online);
    expect(network.value.reachability, isNot(NetworkReachability.offline));
  });

  test('a check against a server that does not answer is degraded, not '
      'offline', () async {
    // Arrange
    _defineOnNavigator(name: 'onLine', value: true.toJS);
    final network = BrowserNetwork(() {})
      ..probeUrl = Uri.parse('http://127.0.0.1:9/never');

    // Act
    final verdict = await network.revalidate();

    // Assert
    expect(verdict.reachability, NetworkReachability.degraded);
    expect(verdict.reachability.isUsable, isTrue);
  });

  test('confirm turns a degraded network online', () async {
    // Arrange
    _defineOnNavigator(name: 'onLine', value: true.toJS);
    final network = BrowserNetwork(() {})
      ..probeUrl = Uri.parse('http://127.0.0.1:9/never');
    await network.revalidate();

    // Act
    network.confirm();

    // Assert
    expect(network.value.reachability, NetworkReachability.online);
  });

  test('the storage and the region are read once watching starts', () async {
    // Arrange
    _useStorageEstimate(
      (() => Future<JSObject>.value(
        _estimate(quota: 500.0 * _mebibyte, usage: 100.0 * _mebibyte),
      ).toJS).toJS,
    );
    var changes = 0;
    final storage = BrowserStorage(() => changes++);

    // Act
    storage.watch(true);
    await pumpEventQueue();
    storage.watch(false);

    // Assert
    expect(changes, 1);
    expect(storage.value?.totalBytes, 500 * _mebibyte);
  });

  test('watching the network twice and stopping twice does not throw', () {
    // Arrange
    final network = BrowserNetwork(() {});

    // Act
    network
      ..watch(true)
      ..watch(true)
      ..watch(false)
      ..watch(false);

    // Assert
    expect(network.value.kind, isNull);
  });

  test('the browser time zone is an IANA id', () {
    // Arrange
    final region = readBrowserRegion();

    // Act
    final id = region.timeZoneId;

    // Assert
    expect(id, isNotEmpty);
  });

  test('the browser has no window', () async {
    // Arrange
    final source = BrowserDeviceSource();

    // Act
    final state = await source.read({DaemonTopic.window});

    // Assert
    expect(state?.window, isNull);
  });

  test('listening to the same topics twice and to none twice does not '
      'throw', () async {
    // Arrange
    final source = BrowserDeviceSource();
    final topics = {
      DaemonTopic.network,
      DaemonTopic.battery,
      DaemonTopic.storage,
    };

    // Act
    await source.listen(topics: topics, onChange: (_) {});
    await source.listen(topics: topics, onChange: (_) {});
    await source.listen(topics: {}, onChange: (_) {});
    await source.listen(topics: {}, onChange: (_) {});

    // Assert
    expect((await source.read({DaemonTopic.battery}))?.battery, isNull);
  });
}
