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

/// Marks a function of `lib/init.dart` that runs once before any service
/// is created.
///
/// Use it for work the whole app needs before its services exist and that
/// belongs to no service: setting the default locale, trusting a
/// certificate, registering a handler. Without it, that work goes in the constructor of a service
/// chosen for it, or in `main` before `FiberServices.initialize()`, where the
/// logs, the preferences and the database are not ready yet.
///
/// ```dart
/// // lib/init.dart
/// @Initialize()
/// void setDefaultLocale() {
///   Intl.defaultLocale = 'fr_FR';
/// }
///
/// @Initialize()
/// Future<void> trustCompanyCertificate() async {
///   final certificate = await rootBundle.load('assets/company_ca.pem');
///   SecurityContext.defaultContext.setTrustedCertificatesBytes(certificate.buffer.asUint8List());
/// }
/// ```
///
/// The generated `Services.initialize()` calls these functions first, in the
/// order of the file and one after the other, awaiting the ones that return
/// a `Future`. They run once the logs, the preferences and the database are
/// ready, and again on each later start, such as after a
/// `FiberServices.reset()` in a test.
///
/// When one of them throws, the start stops with its error, as when the
/// `initialize()` of a service throws: nothing is created, what was started is
/// released, and a later call tries again.
///
/// The build stops when the annotation is outside of `lib/init.dart`, or on
/// a function that is private, has a parameter or a type parameter, or
/// returns anything else than `void` or `Future<void>`. A function that
/// returns `void` cannot be `async`, since it could not be awaited: it
/// returns `Future<void>`.
@Target({TargetKind.function})
final class Initialize {
  /// Marks a function of `lib/init.dart` to run before the services are
  /// created.
  const Initialize();
}
