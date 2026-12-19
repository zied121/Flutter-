import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Future<void> bootstrapPlatformDatabase() async {
  databaseFactory = databaseFactoryFfiWeb;
}

/// On the web the file name is the IndexedDB database name.
Future<String> platformDatabasePath(String fileName) async => fileName;
