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
import 'package:fiber_services/testing.dart';
import 'package:fiber_services_example/gen/jobs.g.dart';
import 'package:fiber_services_example/src/jobs/jobs_page.dart';
import 'package:flutter/material.dart';

Future<void> _start(WidgetTester tester) async {
  await tester.runAsync(
    () => startJobsForTest(registry: FiberServicesExampleJobs.registry),
  );
  addTearDown(() => tester.runAsync(Jobs.dispose));
  await tester.pumpWidget(const MaterialApp(home: JobsPage()));
}

Future<void> _pumpUntil({
  required WidgetTester tester,
  required Finder finder,
}) async {
  for (var round = 0; round < 500 && finder.evaluate().isEmpty; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  testWidgets('a job runs to the end', (tester) async {
    // Arrange
    await _start(tester);

    // Act
    await tester.tap(find.text('Count to 5'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    // Assert
    expect(find.text('Done: 1'), findsOneWidget);
    expect(find.text('Pending: 0'), findsOneWidget);
  });

  testWidgets('a unique key keeps one job for two taps', (tester) async {
    // Arrange
    await _start(tester);

    // Act
    await tester.tap(find.text('Count to 5, once'));
    await tester.tap(find.text('Count to 5, once'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    // Assert
    expect(find.text('Done: 1'), findsOneWidget);
  });

  testWidgets('a failed attempt is tried again after its wait', (tester) async {
    // Arrange
    await _start(tester);
    await tester.tap(find.text('Count to 3 after a failure'));
    await tester.pump();
    await tester.pump();
    final waiting = find.text('Pending: 1').evaluate().length;

    // Act
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    // Assert
    expect(waiting, 1);
    expect(find.text('Done: 1'), findsOneWidget);
  });

  testWidgets('a job due later waits for its time', (tester) async {
    // Arrange
    await _start(tester);
    await tester.tap(find.text('Count to 3 in 10 seconds'));
    await tester.pump(const Duration(seconds: 5));
    final early = find.text('Done: 0').evaluate().length;

    // Act
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();

    // Assert
    expect(early, 1);
    expect(find.text('Done: 1'), findsOneWidget);
  });

  testWidgets('a job that computes runs in a worker', (tester) async {
    // Arrange
    await _start(tester);

    // Act
    await tester.tap(find.text('Hash 8 MB in the background'));
    await _pumpUntil(tester: tester, finder: find.text('Done: 1'));

    // Assert
    expect(find.text('Done: 1'), findsOneWidget);
  });
}
