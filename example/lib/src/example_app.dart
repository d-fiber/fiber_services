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

import 'package:fiber_services_example/gen/services.g.dart';
import 'package:fiber_services_example/src/app_preferences.dart';
import 'package:fiber_services_example/src/device/device_state_page.dart';
import 'package:fiber_services_example/src/jobs/jobs_page.dart';
import 'package:fiber_services_example/src/preferences/preferences_page.dart';
import 'package:flutter/material.dart';

/// One screen that reads the services and writes the preferences, and opens
/// the pages of the device, of the jobs and of the preferences.
final class ExampleApp extends StatelessWidget {
  /// The app, once `FiberServices.initialize()` started the services.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder(
    initialData: AppPreferences.theme.value,
    stream: AppPreferences.theme.stream,
    builder: (context, theme) => MaterialApp(
      themeMode: theme.data,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              StreamBuilder(
                initialData: Services.clock.now.value,
                stream: Services.clock.now.stream,
                builder: (context, now) => Text(
                  '${Services.greeting.message} '
                  'It is ${TimeOfDay.fromDateTime(now.requireData).format(context)}.',
                ),
              ),
              Text('Launch ${Services.stats.launchCounter.count}'),
              TextField(
                decoration: const InputDecoration(labelText: 'Your name'),
                onSubmitted: AppPreferences.name.set,
              ),
              StreamBuilder(
                initialData: AppPreferences.excited.value,
                stream: AppPreferences.excited.stream,
                builder: (context, excited) => SwitchListTile(
                  title: const Text('Excited'),
                  value: excited.requireData,
                  onChanged: AppPreferences.excited.set,
                ),
              ),
              TextButton(
                onPressed: () => AppPreferences.theme.update(
                  (theme) =>
                      ThemeMode.values[(theme.index + 1) %
                          ThemeMode.values.length],
                ),
                child: Text('Theme: ${theme.data?.name}'),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const DeviceStatePage(),
                    ),
                  ),
                  child: const Text('Device'),
                ),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const JobsPage(),
                    ),
                  ),
                  child: const Text('Jobs'),
                ),
              ),
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const PreferencesPage(),
                    ),
                  ),
                  child: const Text('Preferences'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
