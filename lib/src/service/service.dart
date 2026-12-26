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

import 'package:fiber_services/src/service/service_impl.dart';
import 'package:meta/meta_meta.dart';

/// Marks a class as a service of the app, created for it and read through
/// a getter of `Services`.
///
/// Use it on every class that holds state or work shared by several
/// screens: a repository, a cache, a connection. Without it, each service
/// is created by hand before `runApp`, in an order that has to be fixed each
/// time a constructor changes. With it, the builder creates the services in
/// the right order and writes their getters.
///
/// ```dart
/// // lib/src/device/network_service.dart
/// @Service()
/// final class NetworkServiceImpl extends ServiceImpl
///     implements NetworkService {
///   final HttpClient _client;
///
///   NetworkServiceImpl(this._client);
/// }
///
/// Services.device.network; // a NetworkService
/// ```
///
/// The class extends or implements [ServiceImpl]. From it, the builder
/// takes:
///
/// - its public unnamed constructor, whose parameters typed as another
///   service receive that service. A required parameter of any other type
///   stops the build; an optional one keeps its default value;
/// - the type it is read as: its abstract superclass, else its only
///   interface, else the class itself;
/// - its getter: that type without its `Service` suffix, in the group of the
///   folder of its file.
///
/// It goes on a class only, not on an enum, a mixin or an extension type.
@Target({TargetKind.classType})
final class Service {
  /// The name of the service, whose lowerCamelCase form is its getter, in
  /// place of the one taken from its type.
  ///
  /// `@Service(name: 'preferences')` on a `SharedPreferencesService` gives
  /// `Services.settings.preferences` rather than
  /// `Services.settings.sharedPreferences`, and `@Service(name:
  /// 'user_preferences')` gives `Services.settings.userPreferences`. It is
  /// written in snake_case, lowercase letters, digits and underscores
  /// starting with a letter, or the build stops.
  final String? name;

  /// Whether the service is created the first time its getter is read,
  /// rather than at the start of the app.
  ///
  /// Use it for a service that only some screens use: it then costs nothing
  /// to the start of the app, nor to the users who never open those screens.
  /// Since a getter cannot wait, a lazy service cannot override
  /// [ServiceImpl.initialize]: the build stops if it does.
  final bool isLazy;

  /// When the service starts, among the services that do not need one
  /// another: `0` when `null`, the smaller first.
  ///
  /// A service always starts after the services its constructor takes, and
  /// the others start together. Use [order] for a need the constructor does
  /// not show: the error reporting, given `order: -1`, is ready before any
  /// other service starts and can report their errors.
  ///
  /// ```dart
  /// @Service(order: -1)
  /// final class CrashReportingServiceImpl extends ServiceImpl implements CrashReportingService {
  ///   @override
  ///   Future<void> initialize() async => listenToErrors();
  /// }
  /// ```
  ///
  /// The build stops when a service has a smaller order than a service it
  /// needs, and when a lazy service has an order.
  final int? order;

  /// Whether the service is only given to the services that need it,
  /// without a getter in `Services`.
  ///
  /// Use it for a service that only exists to be passed to other services,
  /// such as the HTTP client of the other services: the screens cannot
  /// reach it. A test still replaces it with `Services.register()`.
  ///
  /// ```dart
  /// @Service(isInternal: true)
  /// final class HttpServiceImpl extends ServiceImpl implements HttpService {
  ///   ...
  /// }
  ///
  /// @Service()
  /// final class ProductServiceImpl extends ServiceImpl implements ProductService {
  ///   final HttpService _http;
  ///
  ///   ProductServiceImpl(this._http);
  ///
  ///   ...
  /// }
  /// ```
  ///
  /// The build stops when an internal service has a [name], since it has no
  /// getter, and when it is [isLazy] and no service needs it, since nothing
  /// would ever create it.
  final bool isInternal;

  /// Whether `Chrono` times each call of the service: on by default.
  ///
  /// The generated code wraps the service in a class written from its
  /// contract, which times each sync and `Future` method, with the call it
  /// was made from and the device of the moment, and passes the others
  /// through. Turn it off for a service called so often that even the cost
  /// of a timing counts, such as one read on every frame.
  ///
  /// ```dart
  /// @Service(isTraced: false)
  /// final class FrameClockServiceImpl extends ServiceImpl implements FrameClockService {
  ///   ...
  /// }
  /// ```
  ///
  /// A service read as its own class, with no contract, is never timed. The
  /// build stops when a timed service gives a parameter a default value its
  /// contract does not give, since the call through the contract would take
  /// the default of the contract.
  final bool isTraced;

  /// Marks a service, created at the start of the app unless [isLazy] is
  /// `true`, and read through a getter of `Services` unless [isInternal] is
  /// `true`.
  const Service({this.name, this.isLazy = false, this.order, this.isInternal = false, this.isTraced = true});
}
