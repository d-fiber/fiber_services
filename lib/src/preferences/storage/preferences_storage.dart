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

import 'package:fiber_services/src/preferences/storage/selection/stored_json_at_key.dart';
import 'package:fiber_services/src/preferences/storage/selection/stored_json_selection.dart';

/// Where the preferences are kept between two launches of the app: one text
/// of JSON per key.
///
/// The app never reads it directly and keeps its values in the database. A
/// test gives a `MemoryPreferencesStorage` instead, or a storage of its own
/// whose writes fail, to check how the app reacts:
///
/// ```dart
/// await Preferences.initialize(storage: MemoryPreferencesStorage());
/// ```
///
/// A storage names what it reads or writes with a selector, then says what
/// to do with it:
///
/// ```dart
/// await storage.all.get();                    // {launch_count: 2}
/// await storage.key('launch_count').save('3');
/// await storage.key('launch_count').delete();
/// await storage.all.delete();
/// ```
abstract interface class PreferencesStorage {
  /// Every key kept: `get()` gives the JSON text under each one, `delete()`
  /// forgets them all.
  StoredJsonSelection get all;

  /// What is kept under [key]: `get()`, `save(json)` and `delete()`.
  ///
  /// `save` throws when it cannot keep the text, and the preference then
  /// reports `false` from `set`.
  StoredJsonAtKey key(String key);

  /// Releases what this storage holds, on `FiberServices.reset()`. It is
  /// not read after.
  Future<void> dispose();
}
