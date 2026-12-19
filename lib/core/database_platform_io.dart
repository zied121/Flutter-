import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> bootstrapPlatformDatabase() async {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

Future<String> platformDatabasePath(String fileName) async {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    final dir = await getApplicationSupportDirectory();
    return join(dir.path, fileName);
  }
  return join(await getDatabasesPath(), fileName);
}
