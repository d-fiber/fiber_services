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

/// Keeps a list of requirements as the mask of their bits, so that a test
/// task can carry the requirements it declares.
final class RequirementListConverter
    extends ColumnConverter<List<JobRequirement>, int> {
  /// The converter.
  const RequirementListConverter();

  @override
  int toSql(List<JobRequirement> value) =>
      value.fold(0, (mask, requirement) => mask | requirement.bit);

  @override
  List<JobRequirement> fromSql(int value) => [
    for (final requirement in JobRequirement.values)
      if (value & requirement.bit != 0) requirement,
  ];
}

/// Keeps a retry policy as `attempts,first,max`, its waits in
/// microseconds, so that a test task can carry the policy it declares.
final class RetryPolicyConverter extends ColumnConverter<RetryPolicy, String> {
  /// The converter.
  const RetryPolicyConverter();

  @override
  String toSql(RetryPolicy value) =>
      '${value.attempts},${value.first.inMicroseconds},'
      '${value.max.inMicroseconds}';

  @override
  RetryPolicy fromSql(String value) {
    final parts = value.split(',').map(int.parse).toList();
    return RetryPolicy.exponential(
      attempts: parts[0],
      first: Duration(microseconds: parts[1]),
      max: Duration(microseconds: parts[2]),
    );
  }
}
