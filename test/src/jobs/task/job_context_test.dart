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

// The context is internal: the queue creates it for each attempt.
// ignore_for_file: invalid_use_of_internal_member

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter_test/flutter_test.dart';

abstract interface class _NoteService {}

final class _Notes implements _NoteService {}

Matcher _unavailable(String message) => throwsA(
  isA<JobsException>()
      .having((failure) => failure.code, 'code', JobsErrorCode.serviceUnavailable)
      .having((failure) => failure.message, 'message', contains(message)),
);

JobContext _context({Type? serviceType, JobServiceLookup? services}) => JobContext(
  id: const JobId(1),
  attempt: 1,
  idempotencyKey: 'key',
  onProgress: (_) {},
  serviceType: serviceType,
  services: services,
);

void main() {
  test('a task reads the service of its file', () {
    // Arrange
    final notes = _Notes();
    final context = _context(serviceType: _NoteService, services: (_) => notes);

    // Act
    final read = context.service<_NoteService>();

    // Assert
    expect(read, same(notes));
  });

  test('a task that asks for another service is refused', () {
    // Arrange
    final context = _context(serviceType: _NoteService, services: (_) => _Notes());

    // Act
    Object read() => context.service<Object>();

    // Assert
    expect(read, _unavailable('A job reads the service of its file only: _NoteService, not Object.'));
  });

  test('a task of a file without a service has none to read', () {
    // Arrange
    final context = _context(services: (_) => _Notes());

    // Act
    Object read() => context.service<_NoteService>();

    // Assert
    expect(read, _unavailable('declares no service'));
  });

  test('a task away from the services, as in the background, is refused', () {
    // Arrange
    final context = _context(serviceType: _NoteService);

    // Act
    Object read() => context.service<_NoteService>();

    // Assert
    expect(read, _unavailable('a background task does not see the services'));
  });
}
