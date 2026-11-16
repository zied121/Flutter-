import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Tests set this so desktop startup does not call path_provider.
String? localDatabaseDirectoryOverride;

/// sqflite needs a FFI factory on Windows and Linux.
Future<void> bootstrapLocalDatabase() async {
  if (kIsWeb) return;
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

/// Local health data stays in app support on desktop, and in the
/// sqflite databases directory on Android and iOS.
Future<String> appDatabasePath(String fileName) async {
  final override = localDatabaseDirectoryOverride;
  if (override != null) return join(override, fileName);
  if (!kIsWeb &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    final dir = await getApplicationSupportDirectory();
    return join(dir.path, fileName);
  }
  return join(await getDatabasesPath(), fileName);
}
