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

import 'package:fiber_services/src/tooling/generators/jobs/models/job_entry.dart';
import 'package:fiber_services/src/tooling/generators/services/graph/service_graph_error.dart';
import 'package:fiber_services/src/tooling/generators/services/models/service_spec.dart';
import 'package:fiber_services/src/tooling/generators/services/writing/services_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_gen/source_gen.dart';

import '../support/service_specs.dart';

String _flat(String source) => source
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll('( ', '(')
    .replaceAll('[ ', '[')
    .replaceAll(', )', ')')
    .replaceAll(', ]', ']');

void main() {
  test('a package with jobs gets the entry the system runs for its background jobs', () {
    // Arrange
    const jobs = [JobEntry(name: 'sync', className: 'SyncJob', libraryUri: 'package:app/src/sync.dart')];

    // Act
    final source = writeServices(services: const [], jobs: jobs, package: 'app');

    // Assert
    expect(
      source,
      contains(RegExp(r"import 'package:fiber_services/generated\.dart'\s+show [^;]*\brunBackgroundJobs\b")),
    );
    expect(source, contains("backgroundJobsLibrary: 'package:app/gen/services.g.dart',"));
    expect(
      _flat(source),
      contains("@pragma('vm:entry-point') Future<void> fiberBackgroundJobs() => runBackgroundJobs("),
    );
  });

  test('a package without jobs, or written without its name, gets no entry for the system', () {
    // Arrange
    const jobs = [JobEntry(name: 'sync', className: 'SyncJob', libraryUri: 'package:app/src/sync.dart')];

    // Act
    final withoutJobs = writeServices(
      services: [serviceSpec(className: 'Client')],
      package: 'app',
    );
    final withoutName = writeServices(services: const [], jobs: jobs);

    // Assert
    expect(withoutJobs, isNot(contains('fiberBackgroundJobs')));
    expect(withoutName, isNot(contains('fiberBackgroundJobs')));
    expect(withoutName, isNot(contains('backgroundJobsLibrary')));
  });

  test('each service is created after the ones it needs', () {
    // Arrange
    final services = [
      serviceSpec(
        className: 'SyncImpl',
        typeName: 'Sync',
        name: 'sync',
        dependencies: [needs(name: 'network', type: 'Network')],
      ),
      serviceSpec(className: 'NetworkImpl', typeName: 'Network', name: 'network', isInitializeDeclared: true),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    final network = source.indexOf(r'final $network = NetworkImpl();');
    expect(network, greaterThanOrEqualTo(0));
    expect(source.indexOf(r'final $sync = SyncImpl('), greaterThan(network));
    expect(_flat(source), contains(r'await _network.start(service: $network, implementation: $network);'));
    expect(source, contains('network: _network.service'));
  });

  test('an internal service has no getter but is given to the services '
      'that need it', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Client', isInternal: true),
      serviceSpec(
        className: 'Repository',
        dependencies: [needs(name: 'client', type: 'Client')],
      ),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, isNot(contains('Client get client')));
    expect(source, contains('Repository get repository'));
    expect(source, contains(r'final $client = Client();'));
    expect(source, contains('client: _client.service'));
    expect(source, contains(r'_client.fill(service: $client, implementation: $client);'));
    expect(source, contains('if (T == Client) {'));
  });

  test('an internal service creates no folder in the facade', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Network'),
      serviceSpec(className: 'Socket', folders: ['network'], isInternal: true),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, isNot(contains('NetworkServices')));
    expect(source, contains('Network get network'));
  });

  test('refuses an internal lazy service that no service needs', () {
    // Arrange
    final services = [serviceSpec(className: 'Cache', isLazy: true, isInternal: true)];

    // Act
    void write() => writeServices(services: services);

    // Assert
    expect(
      write,
      throwsA(
        isA<InvalidGenerationSourceError>().having(
          (error) => error.message,
          'message',
          contains('nothing would ever create it'),
        ),
      ),
    );
  });

  test('a lazy service is registered with what creates it', () {
    // Arrange
    final services = [serviceSpec(className: 'Cache', isLazy: true)];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('_cache.setLazy(create: () => Cache());'));
  });

  test('the getters are grouped like the folders', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Language', folders: ['app']),
      serviceSpec(className: 'Network', folders: ['device', 'net']),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('static const AppServices app = AppServices._();'));
    expect(source, contains('DeviceNetServices get net =>'));
    expect(source, contains('final class DeviceNetServices {'));
  });

  test('a parameter no service fills stops the build', () {
    // Arrange
    final services = [
      serviceSpec(
        className: 'Clock',
        dependencies: [needs(name: 'zone', type: 'Zone')],
      ),
    ];

    // Act
    String write() => writeServices(services: services);

    // Assert
    expect(write, throwsA(isA<MissingDependencyError>()));
  });

  test('order places the services that do not need each other', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Alpha'),
      serviceSpec(className: 'Beta', order: -1),
      serviceSpec(className: 'Gamma', order: 2),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    final beta = source.indexOf(r'final $beta');
    final alpha = source.indexOf(r'final $alpha');
    final gamma = source.indexOf(r'final $gamma');
    expect(beta, lessThan(alpha));
    expect(alpha, lessThan(gamma));
  });

  test('a dependency of the same order is still created first', () {
    // Arrange
    final services = [
      serviceSpec(
        className: 'Sync',
        order: 1,
        dependencies: [needs(name: 'network', type: 'Network')],
      ),
      serviceSpec(className: 'Network', order: 1),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source.indexOf(r'final $network'), lessThan(source.indexOf(r'final $sync')));
  });

  test('a service that does not override init() is not initialised', () {
    // Arrange
    final services = [serviceSpec(className: 'Clock')];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, isNot(contains('.init()')));
    expect(source, contains('static Future<void> initialize() => _scope.initialize(_create);'));
  });

  test('the services that do not need each other init together', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Alpha', isInitializeDeclared: true),
      serviceSpec(className: 'Beta', isInitializeDeclared: true),
      serviceSpec(
        className: 'Gamma',
        isInitializeDeclared: true,
        dependencies: [needs(name: 'a', type: 'Alpha')],
      ),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    final flat = _flat(source);
    final together = flat.indexOf(
      r'await Future.wait([_alpha.start(service: $alpha, implementation: $alpha), '
      r'_beta.start(service: $beta, implementation: $beta)]);',
    );
    expect(together, greaterThanOrEqualTo(0));
    expect(flat.indexOf(r'final $gamma = Gamma(a: _alpha.service);'), greaterThan(together));
    expect(flat, contains(r'await _gamma.start(service: $gamma, implementation: $gamma);'));
  });

  test('FiberServices starts the logs and the preferences, then the '
      'services, and leaves the analytics to a service', () {
    // Arrange
    final services = [serviceSpec(className: 'Network', isInitializeDeclared: true)];

    // Act
    final source = writeServices(services: services);

    // Assert
    final flat = source.replaceAll(RegExp(r'\s+'), ' ');
    expect(source, contains('abstract final class FiberServices {'));
    expect(flat, contains('LogOptions log = const LogOptions()'));
    expect(flat, isNot(contains('AnalytikaOptions')));
    expect(flat, isNot(contains('AnalytikaSender')));
    expect(
      flat,
      contains('ServicesStartup.initialize( createServices: Services.initialize, resetServices: Services.reset,'),
    );
  });

  test('FiberServices takes a database and sources in memory for a test', () {
    // Arrange
    final services = [serviceSpec(className: 'Network')];

    // Act
    final source = writeServices(services: services);

    // Assert
    final flat = source.replaceAll(RegExp(r'\s+'), ' ');
    expect(flat, contains('@visibleForTesting CommonDatabase? database'));
    expect(flat, contains('@visibleForTesting LogDeviceSource? logDevice'));
    expect(flat, contains('@visibleForTesting AnalytikaDeviceSource? analytikaDevice'));
    expect(flat, contains('@visibleForTesting PreferencesStorage? preferences'));
  });

  test('Services.initialize only creates the services', () {
    // Arrange
    final services = [serviceSpec(className: 'Network', isInitializeDeclared: true)];

    // Act
    final source = writeServices(services: services);

    // Assert
    final facade = source.substring(0, source.indexOf('abstract final class FiberServices'));
    final code = facade.split('\n').where((line) => !line.trimLeft().startsWith('///')).join('\n');
    expect(_flat(code), contains(r'await _network.start(service: $network, implementation: $network);'));
    expect(code, isNot(contains('Preferences.initialize')));
    expect(code, isNot(contains('Logan.initialize')));
    expect(code, isNot(contains('Analytika.initialize')));
  });

  test('FiberServices is written with no service', () {
    // Arrange
    final services = <ServiceSpec>[];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('abstract final class FiberServices {'));
    expect(source, contains('static Future<void> _create() async {'));
  });

  test('Services.reset only forgets the services, and FiberServices resets '
      'the rest with them, both for tests only', () {
    // Arrange
    final services = [serviceSpec(className: 'Network')];

    // Act
    final source = writeServices(services: services);

    // Assert
    final flat = source.replaceAll(RegExp(r'\s+'), ' ');
    expect(flat, contains('@visibleForTesting static Future<void> reset() => _scope.reset();'));
    expect(flat, contains('@visibleForTesting static Future<void> reset() => ServicesStartup.reset(Services.reset);'));
    expect(flat, isNot(contains('dispose')));
  });

  test('Services and FiberServices tell whether they are initialized as an '
      'observable', () {
    // Arrange
    final services = [serviceSpec(className: 'Network')];

    // Act
    final source = writeServices(services: services);

    // Assert
    final flat = source.replaceAll(RegExp(r'\s+'), ' ');
    expect(flat, contains('static Observable<bool> get isInitialized => _scope.isInitialized;'));
    expect(
      flat,
      contains(
        'static Observable<bool> get isInitialized => '
        'ServicesStartup.isInitialized;',
      ),
    );
    expect(source, isNot(contains('static bool get isInitialized')));
    expect(source, contains(' Observable,'));
  });

  test('refuses a first folder that would name its class FiberServices', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Network', folders: ['fiber']),
    ];

    // Act
    void write() => writeServices(services: services);

    // Assert
    expect(
      write,
      throwsA(
        isA<InvalidGenerationSourceError>().having((error) => error.message, 'message', contains('FiberServices')),
      ),
    );
  });

  test('accepts a folder named fiber below the first one', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Network', folders: ['app', 'fiber']),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('final class AppFiberServices {'));
  });

  test('a smaller order inits before a larger one starts', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Reporter', isInitializeDeclared: true, order: -1),
      serviceSpec(className: 'Network', isInitializeDeclared: true),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, isNot(contains(r'Future.wait([$')));
    expect(
      _flat(source).indexOf(r'await _reporter.start(service: $reporter'),
      lessThan(_flat(source).indexOf(r'final $network = Network();')),
    );
  });

  test('a service needed through a lazy one is ready before it', () {
    // Arrange
    final services = [
      serviceSpec(
        className: 'A',
        isInitializeDeclared: true,
        dependencies: [needs(name: 'cache', type: 'Cache')],
      ),
      serviceSpec(
        className: 'Cache',
        isLazy: true,
        dependencies: [needs(name: 'b', type: 'B')],
      ),
      serviceSpec(className: 'B', isInitializeDeclared: true),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source.indexOf(r'_b.set(service: $b);'), lessThan(source.indexOf(r'final $a = A(cache: _cache.service);')));
  });

  test('two getters of the same name in two folders get their own slots', () {
    // Arrange
    final services = [
      serviceSpec(className: 'Network', name: 'network', folders: ['device']),
      serviceSpec(className: 'Backend', name: 'network', folders: ['server']),
    ];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('Services._deviceNetwork.service'));
    expect(source, contains('Services._serverNetwork.service'));
  });

  test('register puts a fake in the slot of its type', () {
    // Arrange
    final services = [serviceSpec(className: 'NetworkImpl', typeName: 'Network', name: 'network')];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('if (T == Network) {'));
    expect(source, contains('_network.set(service as Network);'));
    expect(source, contains('static void register<T extends Object>({required T service}) {'));
    expect(source, contains('throw ServiceNotRegistrableError(T);'));
  });

  group('refuses', () {
    final refused = throwsA(isA<InvalidGenerationSourceError>());

    test('a service ordered before a service it needs', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'Reporter',
          order: -1,
          dependencies: [needs(name: 'network', type: 'Network')],
        ),
        serviceSpec(className: 'Network'),
      ];

      // Act
      String write() => writeServices(services: services);

      // Assert
      expect(
        write,
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (error) => error.message,
            'message',
            contains('Reporter (order: -1) needs Network (order: 0)'),
          ),
        ),
      );
    });

    test('an order broken through a lazy service', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'A',
          order: -1,
          dependencies: [needs(name: 'cache', type: 'Cache')],
        ),
        serviceSpec(
          className: 'Cache',
          isLazy: true,
          dependencies: [needs(name: 'b', type: 'B')],
        ),
        serviceSpec(className: 'B'),
      ];

      // Act
      String write() => writeServices(services: services);

      // Assert
      expect(write, refused);
    });

    test('two services registered as the same type', () {
      // Arrange
      final services = [
        serviceSpec(className: 'A', typeName: 'Store', name: 'a'),
        serviceSpec(className: 'B', typeName: 'Store', name: 'b'),
      ];

      // Act
      String write() => writeServices(services: services);

      // Assert
      expect(write, refused);
    });

    test('a required parameter no service gives', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'Sync',
          dependencies: [needs(name: 'network', type: 'Network')],
        ),
      ];

      // Act
      String write() => writeServices(services: services);

      // Assert
      expect(write, refused);
    });

    test('services that need each other', () {
      // Arrange
      final services = [
        serviceSpec(
          className: 'A',
          dependencies: [needs(name: 'b', type: 'B')],
        ),
        serviceSpec(
          className: 'B',
          dependencies: [needs(name: 'a', type: 'A')],
        ),
      ];

      // Act
      String write() => writeServices(services: services);

      // Assert
      expect(
        write,
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (error) => error.message,
            'message',
            contains('A needs B needs A'),
          ),
        ),
      );
    });

    test('a service and a folder sharing a name', () {
      // Arrange
      final services = [
        serviceSpec(className: 'App'),
        serviceSpec(className: 'Language', folders: ['app']),
      ];

      // Act
      String write() => writeServices(services: services);

      // Assert
      expect(write, refused);
    });
  });

  test('FiberServices lists the jobs in its registry and hands it to the queue', () {
    // Arrange
    final services = [serviceSpec(className: 'Clock')];
    const jobs = [
      JobEntry(
        name: 'upload_backup',
        className: 'UploadBackup',
        libraryUri: 'package:app/src/backup/backup_service.dart',
      ),
      JobEntry(name: 'clean_cache', className: 'CleanCache', libraryUri: 'package:app/src/cache/cache_service.dart'),
    ];

    // Act
    final source = writeServices(services: services, jobs: jobs);

    // Assert
    expect(source, contains(r"import 'package:app/src/backup/backup_service.dart' as $jobs0;"));
    expect(source, contains(r"import 'package:app/src/cache/cache_service.dart' as $jobs1;"));
    expect(source, contains(r'$jobs1.cleanCacheJobType'));
    expect(source.indexOf(r'$jobs1.cleanCacheJobType'), lessThan(source.indexOf(r'$jobs0.uploadBackupJobType')));
    expect(source, contains('static const JobRegistry jobRegistry = JobRegistry(['));
    expect(source, contains('jobRegistry: jobRegistry,'));
    expect(source, contains('JobsOptions jobs = const JobsOptions(),'));
  });

  test('FiberServices hands an empty registry without jobs', () {
    // Arrange
    final services = [serviceSpec(className: 'Clock')];

    // Act
    final source = writeServices(services: services);

    // Assert
    expect(source, contains('static const JobRegistry jobRegistry = JobRegistry.empty;'));
    expect(source, isNot(contains(r'$jobs')));
  });

  test('two jobs of the same name are refused', () {
    // Arrange
    final services = [serviceSpec(className: 'Clock')];
    const jobs = [
      JobEntry(name: 'sync', className: 'SyncTasks', libraryUri: 'package:app/src/tasks/task_service.dart'),
      JobEntry(name: 'sync', className: 'SyncNotes', libraryUri: 'package:app/src/notes/note_service.dart'),
    ];

    // Act
    void write() => writeServices(services: services, jobs: jobs);

    // Assert
    expect(
      write,
      throwsA(
        isA<InvalidGenerationSourceError>().having(
          (error) => error.message,
          'message',
          contains("The job name 'sync' is taken by both"),
        ),
      ),
    );
  });
}
