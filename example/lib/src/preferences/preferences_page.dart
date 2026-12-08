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
import 'package:fiber_services_example/src/app_preferences.dart';
import 'package:fiber_services_example/src/preferences/page_preferences.dart';
import 'package:flutter/material.dart';

/// A page that reads, writes and follows preferences: a count, an
/// encrypted nickname and the theme of the app.
final class PreferencesPage extends StatelessWidget {
  /// The page.
  const PreferencesPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Preferences')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StreamBuilder<String?>(
          initialData: PagePreferences.nickname.value,
          stream: PagePreferences.nickname.stream,
          builder: (context, nickname) =>
              Text('Hello, ${nickname.data ?? 'stranger'}'),
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Your nickname'),
          onSubmitted: PagePreferences.nickname.set,
        ),
        StreamBuilder<int>(
          initialData: PagePreferences.taps.value,
          stream: PagePreferences.taps.stream,
          builder: (context, taps) => Text('Tapped ${taps.requireData} times'),
        ),
        FilledButton(
          onPressed: () => PagePreferences.taps.update((taps) => taps + 1),
          child: const Text('Tap'),
        ),
        StreamBuilder<ThemeMode>(
          initialData: AppPreferences.theme.value,
          stream: AppPreferences.theme.stream,
          builder: (context, theme) => OutlinedButton(
            onPressed: () => AppPreferences.theme.update(
              (theme) =>
                  ThemeMode.values[(theme.index + 1) % ThemeMode.values.length],
            ),
            child: Text('Theme: ${theme.requireData.name}'),
          ),
        ),
        TextButton(
          onPressed: Preferences.store.clear,
          child: const Text('Forget every preference'),
        ),
      ],
    ),
  );
}
