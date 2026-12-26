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
import 'package:flutter/foundation.dart';

import 'scripts.dart';

part '../../../gen/jobs/support/jobs/tasks/typed_task.g.dart';

/// A color, kept by name.
enum Shade {
  /// Red.
  red,

  /// Green.
  green,
}

/// An id over an int.
extension type const PhotoId(int value) implements Object {}

/// A text over a String, built back by a cast: its constructor is private.
extension type Slug._(String text) implements Object {
  /// A slug of [text].
  factory Slug.of(String text) => Slug._(text);
}

/// A point, kept by a converter as `x,y`.
@immutable
final class Point with Parity {
  /// Its abscissa.
  final int x;

  /// Its ordinate.
  final int y;

  /// The point at [x], [y].
  const Point({required this.x, required this.y});

  @override
  void props(ParityProps props) => props
    ..value(name: 'x', value: x)
    ..value(name: 'y', value: y);
}

/// Keeps a [Point] as `x,y`.
final class PointConverter extends ColumnConverter<Point, String> {
  /// The converter.
  const PointConverter();

  @override
  String toSql(Point value) => '${value.x},${value.y}';

  @override
  Point fromSql(String value) {
    final parts = value.split(',');
    return Point(x: int.parse(parts.first), y: int.parse(parts.last));
  }
}

/// A task with a field of each type a job keeps.
@Job(name: 'typed')
final class TypedTask extends JobTask {
  /// An int.
  final int count;

  /// A double.
  final double ratio;

  /// A bool.
  final bool flag;

  /// A String.
  final String text;

  /// A DateTime.
  final DateTime at;

  /// A Duration.
  final Duration wait;

  /// Bytes.
  final Uint8List bytes;

  /// An enum.
  final Shade shade;

  /// An extension type with a public constructor.
  final PhotoId photo;

  /// An extension type with a private constructor.
  final Slug slug;

  /// A converted value.
  @Convert(PointConverter())
  final Point point;

  /// A nullable int.
  final int? maybeCount;

  /// A nullable DateTime.
  final DateTime? maybeAt;

  /// A nullable enum.
  final Shade? maybeShade;

  /// A nullable extension type.
  final PhotoId? maybePhoto;

  /// Nullable bytes.
  final Uint8List? maybeBytes;

  /// A nullable converted value.
  @Convert(PointConverter())
  final Point? maybePoint;

  /// A task with every field.
  const TypedTask({
    required this.count,
    required this.ratio,
    required this.flag,
    required this.text,
    required this.at,
    required this.wait,
    required this.bytes,
    required this.shade,
    required this.photo,
    required this.slug,
    required this.point,
    this.maybeCount,
    this.maybeAt,
    this.maybeShade,
    this.maybePhoto,
    this.maybeBytes,
    this.maybePoint,
  });

  @override
  Future<JobOutcome> run(JobContext context) async {
    Scripts.received.add(this);
    return const JobOutcome.done();
  }
}
