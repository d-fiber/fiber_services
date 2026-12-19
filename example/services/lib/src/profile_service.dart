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

final PreferenceStringOrNull _name = PreferenceStringOrNull(key: 'name');
final PreferenceStringOrNull _nickname = PreferenceStringOrNull(key: 'nickname', isEncrypted: true);
final PreferenceBoolean _isExcited = PreferenceBoolean(key: 'excited');

/// What the user tells about themselves, kept between two launches.
abstract interface class ProfileService {
  /// The name of the user, or null before they give it.
  Observable<String?> get name;

  /// The nickname of the user, kept encrypted, or null before they give it.
  Observable<String?> get nickname;

  /// Whether the user wants to be greeted with an exclamation mark.
  Observable<bool> get isExcited;

  /// Keeps [text] as the name of the user.
  Future<void> setName(String text);

  /// Keeps [text] as the nickname of the user, encrypted.
  Future<void> setNickname(String text);

  /// Keeps whether the user wants to be greeted with an exclamation mark.
  Future<void> setExcited(bool isNowExcited);
}

@Service()
final class ProfileServiceImpl extends ServiceImpl implements ProfileService {
  @override
  Observable<String?> get name => _name.observable();

  @override
  Observable<String?> get nickname => _nickname.observable();

  @override
  Observable<bool> get isExcited => _isExcited.observable();

  @override
  Future<void> setName(String text) => saveName(text);

  @override
  Future<void> setNickname(String text) => saveNickname(text);

  @override
  Future<void> setExcited(bool isNowExcited) => saveIsExcited(isNowExcited);
}

extension on ProfileServiceImpl {
  Future<bool> saveName(String text) => _name.set(text);

  Future<bool> saveNickname(String text) => _nickname.set(text);

  Future<bool> saveIsExcited(bool isNowExcited) => _isExcited.set(isNowExcited);
}
