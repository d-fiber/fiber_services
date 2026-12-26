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


import 'package:fiber_log/fiber_log.dart';
import 'package:fiber_observable/fiber_observable.dart';
import 'package:fiber_services/src/device/daemon.dart';
import 'package:fiber_services/src/events/events_writer.dart';
import 'package:fiber_services/src/jobs/access/writing/jobs_writer.dart';
import 'package:fiber_services/src/permissions/parts/permission_part.dart';
import 'package:fiber_services/src/permissions/permissions.dart';
import 'package:fiber_services_analytika/fiber_services_analytika.dart';
import 'package:meta/meta.dart';

/// The base of every class annotated with `@Service()`.
///
/// It gives a service one moment to override, [initialize], to get ready
/// before anything reads it, tells when it is ready with [isInitialized],
/// and hands it the tools every service uses: [log], [analytika], [jobs],
/// [events] and [daemon].
///
/// Each service exists once, and is read through the type it implements,
/// never as a `ServiceImpl`: the class below is read as a `NetworkService`.
///
/// ```dart
/// abstract interface class NetworkService {
///   Observable<bool> get isOnline;
/// }
///
/// @Service()
/// final class NetworkServiceImpl extends ServiceImpl implements NetworkService {
///   final ObservableBoolean _isOnline = ObservableBoolean();
///
///   @override
///   Observable<bool> get isOnline => _isOnline.observable();
///
///   @override
///   Future<void> initialize() async => listenToNetwork();
/// }
///
/// extension on NetworkServiceImpl {
///   void listenToNetwork() => daemon.network.stream.listen(onNetwork);
///
///   void onNetwork(DeviceNetwork network) => _isOnline.value = network.isOnline;
/// }
/// ```
///
/// A service lives as long as the app: what it sets up in [initialize],
/// such as a subscription, a timer or its tables, stays until the app is
/// killed, and nothing disposes it. A subscription started once in
/// [initialize]
/// is therefore kept in no field, as above. A test that must not leave a
/// timer or a socket behind replaces the service with a fake through
/// `Services.register()`.
///
/// Only a subscription that starts again, on another source, keeps a
/// field: the old one is cancelled and the field emptied before the next
/// one starts.
///
/// ```dart
/// extension on ChatServiceImpl {
///   Future<void> listenToRoom(RoomId room) async {
///     await _roomSub?.cancel();
///     _roomSub = null;
///     _roomSub = _rooms.messagesOf(room).listen(onMessage);
///   }
/// }
/// ```
///
/// A value that has to be awaited, such as the version of the app, is read
/// in [initialize] into a `late final` field. Nothing reads the service
/// before its [initialize] completes, so the rest of the app reads that
/// value without `await`:
///
/// ```dart
/// abstract interface class PackageInfoService {
///   String get version;
/// }
///
/// @Service()
/// final class PackageInfoServiceImpl extends ServiceImpl implements PackageInfoService {
///   late final PackageInfo _info;
///
///   @override
///   String get version => _info.version;
///
///   @override
///   Future<void> initialize() => readInfo();
/// }
///
/// extension on PackageInfoServiceImpl {
///   Future<void> readInfo() async => _info = await PackageInfo.fromPlatform();
/// }
/// ```
abstract base class ServiceImpl with Initializable {
  /// A service with nothing to prepare, until a subclass overrides
  /// [initialize].
  ServiceImpl();

  /// Prepares this service, once, before anything reads it: loads its data,
  /// adds its listeners, starts its timers.
  ///
  /// The generated `Services.initialize()` runs it once; [isInitialized]
  /// turns `true` when it completes, and `false` again on
  /// `Services.reset()`. The services that need this one are created only
  /// once it completes. Services that do not need one another run their
  /// [initialize] at the same time, so one must not count on another having
  /// run; `@Service(order:)` sets that order when it matters. A lazy service
  /// cannot override it.
  Future<void> initialize() async {}

  /// Runs [initialize] once, through the lifecycle of [Initializable].
  Future<void> _initializeOnce() => initializing(initialize);

  /// Turns [isInitialized] `false` again, once the services forget this
  /// one. Nothing else is undone: a service lives as long as the app.
  Future<void> _disposeOnce() => disposing(() async {});

  /// Writes to the logs of the app from this service:
  ///
  /// ```dart
  /// log.info(message: 'Cart synced.', tag: AppTags.sync, data: {'items': 3});
  /// log.error(message: 'Sync failed.', error: error, stackTrace: stackTrace);
  /// ```
  ///
  /// An entry written before the logs are started, as in a test that creates
  /// the services alone, is kept until they are.
  LogWriter get log => const LogWriter();

  /// Records to the analytics of the app what only this service knows: the
  /// events of its `@Analytics` group, the errors it shows and its retries,
  /// and reads their counts.
  ///
  /// ```dart
  /// @Analytics(tag: 'payment')
  /// abstract final class PaymentAnalytics {
  ///   @Track()
  ///   void succeeded({required int amountCents, required PaymentMethod method});
  /// }
  ///
  /// analytika.payment.succeeded(amountCents: 1200, method: PaymentMethod.card);
  /// analytika.errorShown(AppIds.syncFailed);
  /// final paidOnce = analytika.payment.succeeded.count.value > 0;
  /// ```
  ///
  /// The build writes the event `payment_succeeded`, with the fields
  /// `amount_cents` and `method`, in the part of the file under
  /// `lib/gen/analytika/`.
  ///
  /// Nothing is recorded while no service called `Analytika.initialize()`.
  AnalytikaWriter get analytika => const AnalytikaWriter();

  /// Adds the jobs of this file to the queue, and reads, cancels or retries
  /// any job by its id.
  ///
  /// The builder writes a member per `@Job` class of the file, under its
  /// folders as for `Services`:
  ///
  /// ```dart
  /// // lib/src/backup/backup_service.dart
  /// final compress = await jobs.backup.compressBackup.add(CompressBackup(name));
  /// await jobs.backup.uploadBackup.add(UploadBackup('$name.gz'), after: [compress]);
  /// ```
  ///
  /// A periodic job is added by the queue alone, so its member has no
  /// `add`. A service reads and changes the jobs here, never through
  /// `Jobs`, which the screens only read.
  JobsWriter get jobs => const JobsWriter();

  /// The events of the services: a service sends those of its own file
  /// and listens to those of any service.
  ///
  /// The builder writes a member per `@Event` class, under the folders of
  /// its file, as for `Services`:
  ///
  /// ```dart
  /// events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId, amountCents: amountCents));
  ///
  /// events.payments.paymentSucceeded.listen((paymentSucceeded) => _paidOrders.add(paymentSucceeded.orderId));
  /// ```
  ///
  /// A service listens once, from its [initialize], and keeps the listen in no
  /// field: the listens are closed when the services stop. The app neither
  /// sends nor listens to the events.
  EventsWriter get events => const EventsWriter();

  /// The device this app runs on: network, battery, memory, window and the
  /// other parts of [Daemon].
  ///
  /// It is the one way to the device in a Fiber app: the device is read by
  /// the native code of fiber_services, and the app has no access to it. A screen that shows the network gets it from a service, which
  /// reads it here and hands out what the screen needs. The types of the
  /// device, such as `DeviceNetwork`, `NetworkKind` or `BatteryState`, come
  /// with `package:fiber_services/fiber_services.dart`.
  ///
  /// Each part is an `Observable`: `value` is the last state known, `stream`
  /// follows each change, and `read()` asks the device now.
  ///
  /// ```dart
  /// Stream<bool> get canSync => daemon.network.stream
  ///     .map((network) => network.isOnline && network.isMetered != true);
  ///
  /// final battery = await daemon.battery.read();
  /// ```
  ///
  /// A test sets what the device reports with
  /// `Daemon.instance.debugOverride`, which this getter reads.
  Daemon get daemon => Daemon.instance;

  /// The permissions of the app: camera, location, photos, notifications
  /// and the other members of [Permissions].
  ///
  /// Using a member here is the whole declaration: the build finds each
  /// `permissions.<member>` with its options, and `fiber build` writes the
  /// native files. The reason the system shows is the row
  /// `permissions;<member>_reason` of the strings of the app, such as
  /// `permissions;camera_reason`; the screen shows the same row before it
  /// asks, when [PermissionPart.isRationaleNeeded] is true.
  ///
  /// ```dart
  /// late final Observable<CameraAccess> cameraAccess = permissions.camera.status.map(accessOf);
  ///
  /// Future<void> allowCamera() => permissions.camera.request();
  /// ```
  ///
  /// Read it as `permissions.<member>`, never kept in a variable or passed
  /// along, and give the options of `request` as constants: the build reads
  /// them. A test sets the answers of the user with `bed.permissions`.
  Permissions get permissions => Permissions.instance;
}

/// Runs the [ServiceImpl.initialize] of [implementation] once, so that its
/// `isInitialized` turns `true` when it completes.
@internal
Future<void> initializeService(ServiceImpl implementation) => implementation._initializeOnce();

/// Turns the `isInitialized` of [implementation] `false` again, once the
/// services forget it.
@internal
Future<void> disposeService(ServiceImpl implementation) => implementation._disposeOnce();
