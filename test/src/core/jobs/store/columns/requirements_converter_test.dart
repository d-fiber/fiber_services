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

import 'package:fiber_services/src/core/jobs/model/job/job_requirement.dart';
import 'package:fiber_services/src/core/jobs/store/columns/requirements_converter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every list of requirements comes back from its mask', () {
    // Arrange
    const converter = RequirementsConverter();
    final lists = [
      <JobRequirement>[],
      [JobRequirement.network],
      [JobRequirement.unmeteredNetwork, JobRequirement.charging],
      JobRequirement.values,
    ];

    // Act
    final masks = lists.map(converter.toSql).toList();
    final back = masks.map(converter.fromSql).toList();

    // Assert
    expect(masks, [0, 1, 6, 7]);
    expect(back, lists);
  });

  test('a requirement listed twice sets its bit once', () {
    // Arrange
    const converter = RequirementsConverter();

    // Act
    final mask = converter.toSql([
      JobRequirement.charging,
      JobRequirement.network,
      JobRequirement.charging,
    ]);

    // Assert
    expect(mask, 5);
    expect(converter.fromSql(mask), [
      JobRequirement.network,
      JobRequirement.charging,
    ]);
  });
}
