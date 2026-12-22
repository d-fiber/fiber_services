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

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fiber_services/fiber_services.dart';
import 'package:flutter/widgets.dart';
import 'package:services/services.dart';

Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  await FiberServices.initialize();
  runApp(const SizedBox.shrink());
  switch (arguments) {
    case ['crash', final kind]:
      await Future<void>.delayed(const Duration(seconds: 3));
      _crash(kind);
    case ['check', final type, final resultPath]:
      exit(_check(type: type, resultPath: resultPath));
    default:
      exit(2);
  }
}

void _crash(String kind) {
  if (kind == 'abort') {
    DynamicLibrary.process().lookupFunction<Void Function(), void Function()>('abort')();
  }
  Pointer<Int32>.fromAddress(0).value = 1;
}

int _check({required String type, required String resultPath}) {
  final crashes = Blackbox.instance.ofType(type).value;
  final crash = crashes.isEmpty ? null : crashes.first;
  final context = crash?.context;
  final failures = [
    if (crash == null) 'no crash of type $type was kept',
    if (crash != null && crash.kind != CrashKind.signal) 'the kind is ${crash.kind.name}',
    if (crash != null && !crash.isFatal) 'the crash is not fatal',
    if (crash != null && crash.platform != CrashPlatform.current) 'the platform is ${crash.platform.name}',
    if (context != null && (context.osName ?? '').isEmpty) 'the context has no system name',
    if (context != null && (context.osVersion ?? '').isEmpty) 'the context has no system version',
    if (context != null && context.appVersion != '1.0.0') 'the context has the app version ${context.appVersion}',
    if (context != null && context.locale == null) 'the context has no locale',
  ];
  final result = {'crashes': crashes.length, 'context': context?.toJson(), 'failures': failures};
  try {
    File(resultPath).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(result));
  } on FileSystemException {
    return 3;
  }
  return failures.isEmpty ? 0 : 1;
}
