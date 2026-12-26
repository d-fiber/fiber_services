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

import 'dart:io';

import 'package:fiber_services/src/tooling/commands/fix/build_inputs.dart';
import 'package:fiber_services/src/tooling/commands/fix/migrations/event_parts.dart';
import 'package:flutter_test/flutter_test.dart';

const String _path = 'lib/src/payments/payment_service.dart';

const String _event = '''
@Event('payment_succeeded')
final class PaymentSucceeded {
  const PaymentSucceeded();
}
''';

String _fixed(String source) => EventParts.fix(source: source, path: _path, package: 'services');

void main() {
  test('a file with an event gets its part and the import of the registry', () {
    // Arrange
    const source = "import 'package:fiber_services/fiber_services.dart';\n\n$_event";

    // Act
    final fixed = _fixed(source);

    // Assert
    expect(
      fixed,
      "import 'package:fiber_services/fiber_services.dart';\n"
      "import 'package:services/gen/events/events.g.dart';\n"
      '\n'
      "part '../../gen/events/payments/payment_service.g.dart';\n"
      '\n'
      '$_event',
    );
  });

  test('a file already fixed is left as it is', () {
    // Arrange
    final source = _fixed("import 'package:fiber_services/fiber_services.dart';\n\n$_event");

    // Act
    final fixed = _fixed(source);

    // Assert
    expect(fixed, source);
  });

  test('a part of the events that points elsewhere is replaced', () {
    // Arrange
    const source =
        "import 'package:fiber_services/fiber_services.dart';\n"
        "import 'package:services/gen/events/events.g.dart';\n"
        '\n'
        "part '../gen/events/payment_service.g.dart';\n"
        '\n'
        '$_event';

    // Act
    final fixed = _fixed(source);

    // Assert
    expect(fixed, contains("part '../../gen/events/payments/payment_service.g.dart';"));
    expect(fixed, isNot(contains("part '../gen/events/payment_service.g.dart';")));
  });

  test('the part of a file without events is removed', () {
    // Arrange
    const source =
        "import 'package:fiber_services/fiber_services.dart';\n"
        '\n'
        "part '../../gen/events/payments/payment_service.g.dart';\n"
        "part '../../gen/jobs/payments/payment_service.g.dart';\n";

    // Act
    final fixed = _fixed(source);

    // Assert
    expect(
      fixed,
      "import 'package:fiber_services/fiber_services.dart';\n\npart '../../gen/jobs/payments/payment_service.g.dart';\n",
    );
  });

  test('a file that listens through events gets the import of the registry', () {
    // Arrange
    const source =
        "import 'package:fiber_services/fiber_services.dart';\n"
        "import 'package:services/src/payments/payment_service.dart';\n"
        '\n'
        'void follow(EventsWriter events) => events.payments.paymentSucceeded.listen(print);\n';

    // Act
    final fixed = _fixed(source);

    // Assert
    expect(fixed, contains("import 'package:services/gen/events/events.g.dart';\nimport 'package:services/src/"));
    expect(fixed, isNot(contains('part ')));
  });

  test('the analytics of a service are no events', () {
    // Arrange
    const source = 'void track() => analytika.payment.succeeded(amountCents: 300);\n';

    // Act
    final fixed = _fixed(source);

    // Assert
    expect(fixed, source);
  });

  test('a new event changes the inputs of the build', () {
    // Act
    final inputs = BuildInputs.inputsOf(_event);

    // Assert
    expect(inputs, "@Event('payment_succeeded')");
  });

  test('a file of lib/src/ itself needs no registry, which declares no folder for it', () {
    // Arrange
    const source = "import 'package:fiber_services/fiber_services.dart';\n\n$_event";

    // Act
    final fixed = EventParts.fix(source: source, path: 'lib/src/tap_service.dart', package: 'services');

    // Assert
    expect(
      fixed,
      "import 'package:fiber_services/fiber_services.dart';\n\npart '../gen/events/tap_service.g.dart';\n\n$_event",
    );
  });

  test('a package is fixed file by file, its generated files left alone', () {
    // Arrange
    final root = Directory.systemTemp.createTempSync('event_parts');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: services\n');
    final file = File('${root.path}/lib/src/payments/payment_service.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(_event);
    final generated = File('${root.path}/lib/gen/events/payments/payment_service.g.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(_event);

    // Act
    final isChanged = EventParts(root).run();
    final isChangedAgain = EventParts(root).run();

    // Assert
    expect(isChanged, isTrue);
    expect(isChangedAgain, isFalse);
    expect(
      file.readAsStringSync(),
      "import 'package:services/gen/events/events.g.dart';\n\n"
      "part '../../gen/events/payments/payment_service.g.dart';\n\n$_event",
    );
    expect(generated.readAsStringSync(), _event);
  });

  test('a package without lib is left as it is', () {
    // Arrange
    final root = Directory.systemTemp.createTempSync('event_parts');
    addTearDown(() => root.deleteSync(recursive: true));

    // Act
    final isChanged = EventParts(root).run();

    // Assert
    expect(isChanged, isFalse);
  });
}
