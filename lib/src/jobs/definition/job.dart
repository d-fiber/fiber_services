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

import 'package:meta/meta_meta.dart';

/// Marks a `JobTask` class as a kind of job, saved under [name].
///
/// Every task needs it: the queue must save the task and rebuild it at the
/// next launch. The task lives in the file of the service that adds it,
/// which adds it through `jobs`, under the folders of the file:
/// `jobs.photos.uploadPhoto.add(UploadPhoto(photo.id))`. The class is a `final class` with a const
/// unnamed constructor whose parameters are its fields (`this.photoId`).
/// Each field is an `int`, `double`, `bool`, `String`, `DateTime`,
/// `Duration`, `Uint8List`, an enum, or an extension type over one of them,
/// nullable or not; any other type needs `@Convert(...)`. Its file declares
/// the part the build writes the code of its jobs to, below its imports:
///
/// ```dart
/// part '../../gen/jobs/photos/photo_service.g.dart';
///
/// @Job(name: 'upload_photo')
/// final class UploadPhoto extends JobTask {
///   final PhotoId photoId;
///
///   const UploadPhoto(this.photoId);
///
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     await context.service<PhotoService>().send(photoId);
///     return const JobOutcome.done();
///   }
/// }
/// ```
///
/// [name] is what is saved: to change it once a version of the app saved
/// such a job, keep the old one in [previousNames]. The class itself can be
/// renamed freely, and a parameter added later has a default value or is
/// nullable, so that the jobs already saved are read back with it.
///
/// A task that computes rather than waits sets [isBackground], so that the
/// screens keep drawing while it runs:
///
/// ```dart
/// @Job(name: 'resize_photo', isBackground: true)
/// final class ResizePhoto extends JobTask {
///   final String path;
///   final int width;
///
///   const ResizePhoto({required this.path, required this.width});
///
///   @override
///   Future<JobOutcome> run(JobContext context) async {
///     final resized = resize(File(path).readAsBytesSync(), width);
///     File('$path.small').writeAsBytesSync(resized);
///     return const JobOutcome.done();
///   }
/// }
/// ```
///
/// A task that repeats, like a sync every few hours, overrides
/// `JobTask.every`: see there.
@Target({TargetKind.classType})
final class Job {
  /// The name saved with the jobs of this class.
  final String name;

  /// Whether the task runs in the background, so that the screens keep
  /// drawing, for a task that keeps the processor busy (resizing an image,
  /// hashing a file). `false` by default: the task runs next to the
  /// screens and uses the services of the app, right for a task that
  /// mostly waits.
  ///
  /// A background task can use its fields, its `JobContext`, files and
  /// plugins, but not the services of the app: the build refuses a class
  /// that reads `context.service`, `log`, `analytika` or `daemon`, or that
  /// names a widget, `Services`, `Jobs`, `Logan` or `Analytika`. It returns
  /// what is worth logging in its result instead, `JobOutcome.fail(reason)`
  /// or the error it throws: the queue already logs each attempt with it.
  /// On the web, the task runs next to the screens.
  ///
  /// ```dart
  /// @Job(name: 'hash_file', isBackground: true)
  /// final class HashFile extends JobTask { ... }
  /// ```
  final bool isBackground;

  /// The names this job was saved under before, newest first, so that the
  /// jobs a device kept under one of them still run once the class is
  /// renamed:
  ///
  /// ```dart
  /// @Job(name: 'upload_photo', previousNames: ['send_photo'])
  /// final class UploadPhoto extends JobTask { ... }
  /// ```
  ///
  /// A job kept under a name no `@Job` carries, after a rename without
  /// [previousNames] or once the app went back to an older version, stays
  /// queued without running, until a version knows its name again.
  final List<String> previousNames;

  /// A kind of job saved under [name], run in the background when
  /// [isBackground], that also reads the jobs saved under [previousNames].
  ///
  /// [name] is made of lowercase letters, digits and underscores, starts
  /// with a letter, and is unique in the app.
  const Job({required this.name, this.isBackground = false, this.previousNames = const []});
}
