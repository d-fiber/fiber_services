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

import 'package:fiber_services/src/jobs/lease/lease_owner.dart';
import 'package:fiber_services/src/jobs/lease/lease_takeover.dart';
import 'package:fiber_services/src/jobs/support/random_uuid.dart';
import 'package:flutter_test/flutter_test.dart';

const LeaseOwner _me = LeaseOwner(process: '100', engine: 'me');
final DateTime _now = DateTime.utc(2026, 5, 4, 12);

LeaseTakeover _rule({bool isOneProcessPerApp = true, List<String> alive = const []}) =>
    LeaseTakeover(me: _me, isOneProcessPerApp: isOneProcessPerApp, isEngineAlive: alive.contains);

void main() {
  test('a job without an owner is taken', () {
    // Arrange
    final rule = _rule();

    // Act
    final isTakeable = rule.isTakeable(owner: null, until: null, now: _now);

    // Assert
    expect(isTakeable, isTrue);
  });

  test('a job of the engine itself is never taken', () {
    // Arrange
    final rule = _rule();

    // Act
    final isTakeable = rule.isTakeable(owner: '100:me', until: _now.subtract(const Duration(hours: 1)), now: _now);

    // Assert
    expect(isTakeable, isFalse);
  });

  test('a job of a live engine of the same process is left to it, however old its lease', () {
    // Arrange
    final rule = _rule(alive: ['wake']);

    // Act
    final isTakeable = rule.isTakeable(owner: '100:wake', until: _now.subtract(const Duration(days: 1)), now: _now);

    // Assert
    expect(isTakeable, isFalse);
  });

  test('a job of a gone engine of the same process is taken, however recent its lease', () {
    // Arrange
    final rule = _rule();

    // Act
    final isTakeable = rule.isTakeable(owner: '100:gone', until: _now.add(const Duration(minutes: 1)), now: _now);

    // Assert
    expect(isTakeable, isTrue);
  });

  test('a job of another process is taken at once where an app has one process', () {
    // Arrange
    final rule = _rule();

    // Act
    final isTakeable = rule.isTakeable(owner: '200:engine', until: _now.add(const Duration(minutes: 1)), now: _now);

    // Assert
    expect(isTakeable, isTrue);
  });

  test('a job of another process is taken only once its lease ran out where an app has many', () {
    // Arrange
    final rule = _rule(isOneProcessPerApp: false);

    // Act
    final isEarlyTakeable = rule.isTakeable(
      owner: '200:engine',
      until: _now.add(const Duration(seconds: 1)),
      now: _now,
    );
    final isLateTakeable = rule.isTakeable(
      owner: '200:engine',
      until: _now.subtract(const Duration(seconds: 1)),
      now: _now,
    );

    // Assert
    expect(isEarlyTakeable, isFalse);
    expect(isLateTakeable, isTrue);
  });

  test('an owner written wrongly reads as no owner', () {
    // Arrange
    const values = ['', 'engine', ':engine', 'process:'];

    // Act
    final parsed = values.map(LeaseOwner.parse).toList();

    // Assert
    expect(parsed, everyElement(isNull));
  });

  test('an owner reads back as it was written', () {
    // Arrange
    const owner = LeaseOwner(process: 'tab:1', engine: 'e');

    // Act
    final parsed = LeaseOwner.parse(owner.value);

    // Assert
    expect(parsed, owner);
    expect(parsed?.toString(), 'tab:1:e');
    expect(parsed.hashCode, owner.hashCode);
  });

  test('a random uuid is of version 4 and new each time', () {
    // Arrange
    final pattern = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

    // Act
    final uuids = [for (var index = 0; index < 100; index++) randomUuid()];

    // Assert
    expect(uuids, everyElement(matches(pattern)));
    expect(uuids.toSet(), hasLength(100));
  });
}
