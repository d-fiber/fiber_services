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
import 'package:flutter_test/flutter_test.dart';

const LogTag _syncTag = LogTag('sync');

final class _CartSynced extends AnalytikaEvent {
  static const AnalytikaEventName eventName = AnalytikaEventName('cart_synced');

  const _CartSynced();

  @override
  AnalytikaEventName get name => eventName;

  @override
  Map<String, Object?> toJson() => const {};
}

final class _CartService extends ServiceImpl {
  void sync() {
    log.info(message: 'Cart synced.', tag: _syncTag);
    analytika.track(const _CartSynced());
    Logan.debug(message: 'Sync done.');
    Analytika.events.track(const _CartSynced());
  }
}

final class _CartLine with Parity {
  final String product;
  final List<int> sizes;

  const _CartLine({required this.product, required this.sizes});

  @override
  void props(ParityProps props) => props
    ..value('product', product)
    ..value('sizes', sizes);
}

void main() {
  test('one import gives the types of every package', () {
    // Arrange
    final isOnboardingDone = PreferenceBoolean(key: 'onboarding_done');

    // Act
    final key = isOnboardingDone.key;

    // Assert
    expect(key, 'onboarding_done');
    expect(Database.fileName, 'app.sqlite');
    expect(const LogOptions().keepFor, LogOptions.defaultKeepFor);
    expect(const AnalytikaOptions().retentionDays, AnalytikaOptions.defaultRetentionDays);
    expect(const JobsOptions().concurrency, 2);
    expect(Jobs.logTag, const LogTag('jobs'));
    expect(const Event('payment_succeeded').name, 'payment_succeeded');
    expect(const EventsWriter(), isA<EventsWriter>());
    expect(const JsonString().decode('a'), 'a');
    expect(const Env(path: '.env').path, '.env');
    expect(const EnvKey('API_URL', defaultValue: 3).defaultValue, 3);
  });

  test('one import gives log and analytika to a service', () {
    // Arrange
    final service = _CartService();

    // Act
    void sync() => service.sync();

    // Assert
    expect(sync, returnsNormally);
    expect(service.log.tag, isNull);
    expect(const LogWriter(_syncTag).tag, _syncTag);
    expect(service.analytika, isA<AnalytikaWriter>());
    expect(const AnalytikaId('pay').name, 'pay');
  });

  test('the one import gives the value equality of parity', () {
    // Arrange
    final line = _CartLine(product: 'tea', sizes: List<int>.of(<int>[1, 2]));

    // Act
    final same = _CartLine(product: 'tea', sizes: List<int>.of(<int>[1, 2]));

    // Assert
    expect(line, same);
    expect(line.hashCode, same.hashCode);
    expect(line.toString(), "_CartLine(product: 'tea', sizes: [1, 2])");
    expect(const DeepEquality().equals(<int>{1, 2}, <int>{2, 1}), isTrue);
  });
}
