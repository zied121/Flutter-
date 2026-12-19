import 'package:path/path.dart';

import 'database_platform_stub.dart'
    if (dart.library.io) 'database_platform_io.dart'
    if (dart.library.html) 'database_platform_web.dart';

/// Tests set this so desktop startup does not call path_provider.
String? localDatabaseDirectoryOverride;

/// sqflite needs a FFI factory on Windows, Linux, and the browser.
Future<void> bootstrapLocalDatabase() => bootstrapPlatformDatabase();

/// Local data stays in app support on desktop, in the sqflite databases
/// directory on Android and iOS, and in IndexedDB on the web.
Future<String> appDatabasePath(String fileName) async {
  final override = localDatabaseDirectoryOverride;
  if (override != null) return join(override, fileName);
  return platformDatabasePath(fileName);
}
